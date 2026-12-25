//+------------------------------------------------------------------+
//| CBoxTrader_TestEA.mq5                                            |
//| Minimal Visual Strategy Tester for CBoxTrader v7                 |
//+------------------------------------------------------------------+
#property strict
#property version "7.01"

#include <BoxTrader\CBoxTrader_v07.mqh>
#include <KeyboardCodes.mqh>

#property description "Refactored CBoxTrader v7 test EA"

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+

input group "=== CBoxTrader Configuration ==="
input int    InpMagicNumber          = 1234;
input string InpComment              = "";

input group "=== Drawing Settings ==="
input int    InpBoxLevelsLength      = 10;
input int    InpBoxLevelsWidth       = 1;
input int    InpBoxBorderWidth       = 1;
input int    InpBoxFontSize          = 8;
input bool   InpDrawLines            = true;
input bool   InpShowHistory          = true;
input int    InpHistorySize          = 3;

input group "=== Trading Settings ==="
input string InpSymbol               = "";
input double InpLot                  = 0.05;
input double InpLotSlope             = 0.65;
input string InpOpeningFiltersNames  = "";
input string InpClosingFiltersNames  = "";
input int    InpNoisePoints         = 100;
input int    InpMovementPoints       = 300;
input int    InpNumberOfPositions    = 4;
input double InpPositionsDistanceSlope = 1.6;

input group "=== Box Exit Settings ==="
input EBoxExitMode InpInitialExitMode = EXIT_BY_BOUNDARY;
input double InpBoxStopLost           = 2.0;
input double InpBoxTargetProfit       = 10.0;

//+------------------------------------------------------------------+
//| Backtest                                                         |
//+------------------------------------------------------------------+
input group "=== Backtest ==="
//--- A UI-less backtest can never plant a box, so this input plants
//--- one box at initialization.
input bool InpPlantOnStart           = false;

input group "=== Indicator Settings ==="


//+------------------------------------------------------------------+
//| Constants                                                        |
//+------------------------------------------------------------------+

#define BUTTON_PLACE_CLOSE   "CBT_TEST_PLACE_CLOSE"
#define BUTTON_STOP_LOST     "CBT_TEST_STOP_LOST"
#define BUTTON_PROFIT        "CBT_TEST_PROFIT"
#define BUTTON_BOUNDARY_EXIT "CBT_TEST_BOUNDARY_EXIT"

//--- KEY MAP ------------------------------------------------------
//--- Every keyboard key the EA listens to is defined here, once.
//--- To rebind a key change the right side of the define only;
//--- OnChartEvent() compares incoming keys against these names.
//---
//--- Values are Windows virtual-key codes. Letters are written as
//--- character constants ('S', 'P', 'B') because their VK code
//--- equals the ASCII code. Arrow and numpad keys use the standard
//--- KEY_* constants, so the binding stays readable.
//---
//--- A name ending in _ALT is an accepted alternative for the same
//--- action.

//--- Levels mode keys: plant a box in that mode, or close the box that
//--- already runs in it (see HandleLevelsModeKey()).
#define KEY_MODE_0      KEY_LEFT      // LEFT arrow key  -> MODE_0
#define KEY_MODE_0_ALT  KEY_NUMPAD4   // numpad 4        -> MODE_0
#define KEY_MODE_1      KEY_UP        // UP arrow key    -> MODE_1
#define KEY_MODE_1_ALT  KEY_NUMPAD8   // numpad 8        -> MODE_1
#define KEY_MODE_2      KEY_DOWN      // DOWN arrow key  -> MODE_2
#define KEY_MODE_2_ALT  KEY_NUMPAD2   // numpad 2        -> MODE_2
#define KEY_MODE_3      KEY_RIGHT     // RIGHT arrow key -> MODE_3
#define KEY_MODE_3_ALT  KEY_NUMPAD6   // numpad 6        -> MODE_3

//--- Exit mode keys: toggle the exit mode (see HandleExitModeToggle()).
#define KEY_STOP_LOST   'S'   // VK 83 -> stop-loss exit
#define KEY_PROFIT      'P'   // VK 80 -> target-profit exit
#define KEY_BOUNDARY    'B'   // VK 66 -> boundary exit

//+------------------------------------------------------------------+
//| Global state                                                     |
//+------------------------------------------------------------------+

CBoxTrader g_box_trader;

string   g_symbol = "";
string   g_last_operation = "Not started";
datetime g_last_operation_time = 0;

ulong g_last_mode0_press_ms = 0;
ulong g_last_mode1_press_ms = 0;
ulong g_last_mode2_press_ms = 0;
ulong g_last_mode3_press_ms = 0;
ulong g_last_stop_press_ms = 0;
ulong g_last_profit_press_ms = 0;
ulong g_last_boundary_press_ms = 0;

//--- Levels mode of a box waiting to be planted once the previously
//--- closed box has left the active slot. -1 means nothing is pending.
int g_pending_levels_mode = -1;

EBoxExitMode g_exit_mode = EXIT_BY_BOUNDARY;

//--- Tester awareness. A non-visual tester run has no usable chart UI,
//--- and a per-tick status panel would dominate the run time.
bool     g_is_tester        = false;
bool     g_interactive      = true;
datetime g_status_bar       = 0;
datetime g_status_operation = 0;

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+

bool GetCurrentBox(SBoxData &box)
{
   if(g_box_trader.GetBoxData(1, box))
      return true;

   return g_box_trader.GetBoxData(0, box);
}

bool HasActiveTrades()
{
   SBoxData box;
   return GetCurrentBox(box);
}

string LevelsModeToString(const EBoxLevelsMode mode)
{
   switch(mode)
   {
      case MODE_1:
         return "MODE_1";

      case MODE_2:
         return "MODE_2";

      case MODE_3:
         return "MODE_3";

      default:
         return "MODE_0";
   }
}

void GetTradeCounts(int &position_count, int &order_count)
{
   position_count = 0;
   order_count = 0;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;

      if((int)PositionGetInteger(POSITION_MAGIC) == InpMagicNumber &&
         PositionGetString(POSITION_SYMBOL) == g_symbol)
      {
         position_count++;
      }
   }

   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      ulong ticket = OrderGetTicket(i);
      if(ticket == 0)
         continue;

      if((int)OrderGetInteger(ORDER_MAGIC) == InpMagicNumber &&
         OrderGetString(ORDER_SYMBOL) == g_symbol)
      {
         order_count++;
      }
   }
}

string BoxStatusToString(const EBoxStatus status)
{
   switch(status)
   {
      case BOX_STATUS_OPENED:
         return "OPENED";

      case BOX_STATUS_CLOSED_BY_STOP_LOST_EXIT:
         return "CLOSED: STOP LOSS";

      case BOX_STATUS_CLOSED_BY_TARGET_PROFIT_EXIT:
         return "CLOSED: TARGET PROFIT";

      case BOX_STATUS_CLOSED_BY_BOUNDARY_EXIT:
         return "CLOSED: BOUNDARY";

      case BOX_STATUS_CLOSED_MANUALLY:
         return "CLOSED: MANUALLY";

      default:
         return "NULL";
   }
}

string ExitModeToString(const EBoxExitMode mode)
{
   switch(mode)
   {
      case EXIT_BY_STOP_LOST:
         return "STOP LOSS";

      case EXIT_BY_TARGET_PROFIT:
         return "TARGET PROFIT";

      case EXIT_BY_BOUNDARY:
         return "BOUNDARY";

      default:
         return "OFF";
   }
}

//+------------------------------------------------------------------+
//| Chart buttons                                                    |
//+------------------------------------------------------------------+

bool CreateButton(const string name,
                  const string text,
                  const int x,
                  const int y,
                  const int width,
                  const color background)
{
   if(ObjectFind(0, name) >= 0)
      ObjectDelete(0, name);

   if(!ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0))
   {
      Print("TestEA: Cannot create button ", name,
            ". Error=", GetLastError());
      return false;
   }

   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, width);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, 40);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 10);
   ObjectSetString(0, name, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, name, OBJPROP_COLOR, clrWhite);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, background);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, clrDarkGray);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, true);
   ObjectSetInteger(0, name, OBJPROP_SELECTED, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, false);
   ObjectSetInteger(0, name, OBJPROP_STATE, false);
   ObjectSetString(0, name, OBJPROP_TEXT, text);

   return true;
}

bool CreateButtons()
{
   if(!CreateButton(BUTTON_PLACE_CLOSE, "PLACE", 100, 30, 130,
                    clrForestGreen))
      return false;

   if(!CreateButton(BUTTON_STOP_LOST, "STOP LOSS: OFF", 240, 30, 150,
                    clrDimGray))
      return false;

   if(!CreateButton(BUTTON_PROFIT, "PROFIT EXIT: OFF", 400, 30, 150,
                    clrDimGray))
      return false;

   if(!CreateButton(BUTTON_BOUNDARY_EXIT, "BOUNDARY EXIT: OFF",
                    560, 30, 180, clrDimGray))
      return false;

   UpdateButtons();
   return true;
}

void UpdateButtons()
{
   bool has_box = HasActiveTrades();

   bool stop_lost_on = (g_exit_mode == EXIT_BY_STOP_LOST);
   bool profit_on = (g_exit_mode == EXIT_BY_TARGET_PROFIT);
   bool boundary_on = (g_exit_mode == EXIT_BY_BOUNDARY);

   if(ObjectFind(0, BUTTON_PLACE_CLOSE) >= 0)
   {
      ObjectSetString(0, BUTTON_PLACE_CLOSE, OBJPROP_TEXT,
                      //has_box ? "(â†‘â†“â†گâ†’) CLOSE" : "(â†‘â†“â†گâ†’) PLACE");
                      has_box ? "(â†‘â†“â†گâ†’) CLOSE" : "(â†‘â†“â†گâ†’) PLACE");
      ObjectSetInteger(0, BUTTON_PLACE_CLOSE, OBJPROP_BGCOLOR,
                       has_box ? clrFireBrick : clrForestGreen);
      ObjectSetInteger(0, BUTTON_PLACE_CLOSE, OBJPROP_STATE, false);
   }

   if(ObjectFind(0, BUTTON_STOP_LOST) >= 0)
   {
      ObjectSetString(0, BUTTON_STOP_LOST, OBJPROP_TEXT,
                      stop_lost_on ? "(S) STOP LOSS: ON" : "(S) STOP LOSS: OFF");
      ObjectSetInteger(0, BUTTON_STOP_LOST, OBJPROP_BGCOLOR,
                       stop_lost_on ? clrRed : clrDimGray);
      ObjectSetInteger(0, BUTTON_STOP_LOST, OBJPROP_STATE,
                       stop_lost_on);
   }

   if(ObjectFind(0, BUTTON_PROFIT) >= 0)
   {
      ObjectSetString(0, BUTTON_PROFIT, OBJPROP_TEXT,
                      profit_on ? "(P) PROFIT EXIT: ON" : "(P) PROFIT EXIT: OFF");
      ObjectSetInteger(0, BUTTON_PROFIT, OBJPROP_BGCOLOR,
                       profit_on ? clrDarkGreen : clrDimGray);
      ObjectSetInteger(0, BUTTON_PROFIT, OBJPROP_STATE, profit_on);
   }

   if(ObjectFind(0, BUTTON_BOUNDARY_EXIT) >= 0)
   {
      ObjectSetString(0, BUTTON_BOUNDARY_EXIT, OBJPROP_TEXT,
                      boundary_on ? "(B) BOUNDARY EXIT: ON"
                                  : "(B) BOUNDARY EXIT: OFF");
      ObjectSetInteger(0, BUTTON_BOUNDARY_EXIT, OBJPROP_BGCOLOR,
                       boundary_on ? clrDarkOrange : clrDimGray);
      ObjectSetInteger(0, BUTTON_BOUNDARY_EXIT, OBJPROP_STATE,
                       boundary_on);
   }

   ChartRedraw();
}

//+------------------------------------------------------------------+
//| Status display                                                   |
//+------------------------------------------------------------------+

void UpdateStatus()
{
   if(!g_interactive)
      return;

   //--- In the tester the panel is rebuilt once per bar and after every
   //--- operation; a per-tick rebuild would dominate the run time.
   if(g_is_tester)
   {
      datetime bar = iTime(_Symbol, _Period, 0);

      if(bar == g_status_bar && g_last_operation_time == g_status_operation)
         return;

      g_status_bar       = bar;
      g_status_operation = g_last_operation_time;
   }

   SBoxData box;
   bool has_box = GetCurrentBox(box);

   int positions = 0;
   int orders = 0;
   GetTradeCounts(positions, orders);

   int digits = (int)SymbolInfoInteger(g_symbol, SYMBOL_DIGITS);

   string operation_time = "N/A";
   if(g_last_operation_time > 0)
   {
      operation_time = TimeToString(g_last_operation_time,
                                    TIME_DATE | TIME_SECONDS);
   }

   string status = "CBoxTrader Test EA\n";
   status += "------------------------------\n";
   status += "Symbol: " + g_symbol + "\n";
   status += "Magic: " + IntegerToString(InpMagicNumber) + "\n";
   status += "Trading: " +
             ((TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) &&
               MQLInfoInteger(MQL_TRADE_ALLOWED))
              ? "ENABLED"
              : "DISABLED - turn on Algo Trading (Ctrl+E)") + "\n";
   status += "Box: " + (has_box ? BoxStatusToString(box.box_status)
                                : "NO OPEN BOX") + "\n";
   status += "Open positions: " + IntegerToString(positions) + "\n";
   status += "Pending orders: " + IntegerToString(orders) + "\n";
   status += "Exit mode: " + ExitModeToString(g_exit_mode) + "\n";
   status += "Levels mode: " +
             LevelsModeToString(has_box ? box.levels_mode
                                        : g_box_trader.GetLevelsMode()) + "\n";

   if(has_box)
   {
      status += "Box profit: " + DoubleToString(box.box_profit, 2) + "\n";
      status += "Levels: " + IntegerToString(ArraySize(box.levels)) + "\n";
      status += "Stop-loss: " + DoubleToString(box.box_stop_lost, 2) + "\n";
      status += "Target profit: " +
                DoubleToString(box.box_target_profit, 2) + "\n";
      status += "Movement points: " + IntegerToString(box.movement_points) + "\n";
      status += "Positions: " +
                IntegerToString(box.number_of_positions) + "\n";

      if(ArraySize(box.levels) > 0)
      {
         status += "First level: " +
                   DoubleToString(box.levels[0].price, digits) + "\n";
      }
   }

   status += "------------------------------\n";
   status += "Last operation: " + g_last_operation + "\n";
   status += "Operation time: " + operation_time + "\n";
   status += "------------------------------\n";
   status += "LEFT: MODE_0   UP: MODE_1   DOWN: MODE_2   RIGHT: MODE_3\n";
   status += "S: STOP LOSS   P: PROFIT EXIT   B: BOUNDARY EXIT";

   Comment(status);
   UpdateButtons();
}

//+------------------------------------------------------------------+
//| Place a box                                                      |
//+------------------------------------------------------------------+

bool PlaceBox()
{
   return g_box_trader.PlantPositions();
}

//+------------------------------------------------------------------+
//| User actions                                                     |
//+------------------------------------------------------------------+

void HandlePlaceClose()
{
   if(HasActiveTrades())
   {
      Print("TestEA: Manual close requested.");

      if(g_box_trader.CloseCurrentBox())
         g_last_operation = "Manual CLOSE requested";
      else
         g_last_operation = "Manual CLOSE failed";
   }
   else
   {
      if(PlaceBox())
      {
         g_last_operation = "PLACE accepted";
         Print("TestEA: Box placement requested.");
      }
      else
      {
         g_last_operation = "PLACE failed";
         Print("TestEA: Box placement failed.");
      }
   }

   g_last_operation_time = TimeCurrent();
   UpdateStatus();
}

//--- Plants the box remembered by g_pending_levels_mode.
//--- CBoxTrader releases the active box slot only on the next OnTick(),
//--- so a placement requested right after a close is retried there.
bool TryPlantPendingLevelsMode()
{
   if(g_pending_levels_mode < 0)
      return false;

   //--- The closed box still occupies the active slot; retry on next tick.
   if(HasActiveTrades())
   {
      g_last_operation = "PLACE pending: " +
         LevelsModeToString((EBoxLevelsMode)g_pending_levels_mode);
      return false;
   }

   EBoxLevelsMode mode = (EBoxLevelsMode)g_pending_levels_mode;
   g_pending_levels_mode = -1;

   //--- The key selects the levels mode of the box being planted.
   g_box_trader.SetLevelsMode(mode);

   if(!g_box_trader.PlantPositions())
   {
      Print("TestEA: Box placement failed in ", LevelsModeToString(mode));
      g_last_operation = "PLACE failed: " + LevelsModeToString(mode);
      return false;
   }

   Print("TestEA: Box placement requested in ", LevelsModeToString(mode));
   g_last_operation = "PLACE accepted: " + LevelsModeToString(mode);
   return true;
}

//--- Right / Up / Down arrow: one key per levels mode.
//---    no active box            -> place a box in requested_mode
//---    active box in same mode   -> close that box
//---    active box in other mode  -> close it, then place requested_mode
void HandleLevelsModeKey(const EBoxLevelsMode requested_mode,
                         ulong &last_press_ms)
{
   if(IsDebounced(last_press_ms))
      return;

   SBoxData box;
   bool has_box = GetCurrentBox(box);

   //--- Same mode already running: the key works as a close command.
   if(has_box && box.levels_mode == requested_mode)
   {
      Print("TestEA: Manual close of box in ",
            LevelsModeToString(requested_mode));

      g_pending_levels_mode = -1;

      if(g_box_trader.CloseCurrentBox())
         g_last_operation = "CLOSED " + LevelsModeToString(requested_mode);
      else
         g_last_operation = "Manual CLOSE failed";

      g_last_operation_time = TimeCurrent();
      UpdateStatus();
      return;
   }

   //--- Any other active box is closed first, whatever its levels mode.
   if(has_box)
   {
      Print("TestEA: Closing box in ", LevelsModeToString(box.levels_mode),
            " before placing ", LevelsModeToString(requested_mode));

      if(!g_box_trader.CloseCurrentBox())
      {
         g_pending_levels_mode = -1;
         g_last_operation = "Manual CLOSE failed";
         g_last_operation_time = TimeCurrent();
         UpdateStatus();
         return;
      }
   }

   g_pending_levels_mode = (int)requested_mode;

   //--- Placement may be deferred by one tick when a box was just closed.
   TryPlantPendingLevelsMode();

   g_last_operation_time = TimeCurrent();
   UpdateStatus();
}

void HandleExitModeToggle(const EBoxExitMode requested_mode)
{
   if(g_exit_mode == requested_mode)
      g_exit_mode = EXIT_NULL;
   else
      g_exit_mode = requested_mode;

   g_box_trader.SetExitMode(g_exit_mode);

   Print("TestEA: Exit mode ", ExitModeToString(g_exit_mode));

   g_last_operation = "Exit mode: " + ExitModeToString(g_exit_mode);
   g_last_operation_time = TimeCurrent();

   UpdateStatus();
}

void HandleButtonClick(const string name)
{
   if(name == BUTTON_PLACE_CLOSE)
      HandlePlaceClose();
   else if(name == BUTTON_STOP_LOST)
      HandleExitModeToggle(EXIT_BY_STOP_LOST);
   else if(name == BUTTON_PROFIT)
      HandleExitModeToggle(EXIT_BY_TARGET_PROFIT);
   else if(name == BUTTON_BOUNDARY_EXIT)
      HandleExitModeToggle(EXIT_BY_BOUNDARY);

   UpdateStatus();
}

//+------------------------------------------------------------------+
//| Keyboard debounce                                                |
//+------------------------------------------------------------------+

bool IsDebounced(ulong &last_press_ms)
{
   ulong now_ms = GetTickCount64();

   if(last_press_ms > 0 && now_ms - last_press_ms < 350)
      return true;

   last_press_ms = now_ms;
   return false;
}

//+------------------------------------------------------------------+
//| Indicators                                                       |
//+------------------------------------------------------------------+

//--- Indicator handles are created once in OnInit and released in
//--- OnDeinit, so the EA never opens them per tick.
int g_indicator_handles[];

void CreateIndicators()
{
   ArrayResize(g_indicator_handles, 0);

   //--- Add indicator handles here, for example:
   //--- int handle = iMA(g_symbol, _Period, 14, 0, MODE_EMA, PRICE_CLOSE);
   //--- if(handle == INVALID_HANDLE)
   //--- {
   //---    Print("TestEA: Cannot create indicator handle.");
   //---    return;
   //--- }
   //--- int count = ArraySize(g_indicator_handles);
   //--- if(ArrayResize(g_indicator_handles, count + 1) == count + 1)
   //---    g_indicator_handles[count] = handle;
   
}

void ReleaseIndicators()
{
   for(int i = 0; i < ArraySize(g_indicator_handles); i++)
   {
      if(g_indicator_handles[i] != INVALID_HANDLE)
         IndicatorRelease(g_indicator_handles[i]);
   }

   ArrayResize(g_indicator_handles, 0);
}

//+------------------------------------------------------------------+
//| Expert events                                                    |
//+------------------------------------------------------------------+

int OnInit()
{
   g_symbol = (InpSymbol == "") ? _Symbol : InpSymbol;

   if(!SymbolSelect(g_symbol, true))
   {
      Print("TestEA: Cannot select symbol ", g_symbol);
      return INIT_FAILED;
   }

   g_exit_mode = InpInitialExitMode;

   g_box_trader.OnCreate(
      InpMagicNumber,
      InpComment,
      InpBoxLevelsLength,
      InpBoxLevelsWidth,
      InpBoxBorderWidth,
      InpBoxFontSize,
      InpDrawLines,
      InpShowHistory,
      InpHistorySize,
      g_symbol,
      InpLot,
      InpOpeningFiltersNames,
      InpClosingFiltersNames,
      InpNumberOfPositions,
      InpMovementPoints,
      InpNoisePoints,
      MODE_0,
      InpPositionsDistanceSlope,
      InpLotSlope,
      g_exit_mode,
      InpBoxStopLost,
      InpBoxTargetProfit
   );

   g_is_tester   = (MQLInfoInteger(MQL_TESTER) != 0);
   g_interactive = (!g_is_tester) || (MQLInfoInteger(MQL_VISUAL_MODE) != 0);

   //--- A timeframe / symbol / template change re-runs OnInit(). Restore the
   //--- box that is still open on the account instead of starting empty,
   //--- otherwise the next key press would plant a second box.
   SBoxData restored_box;

   if(g_box_trader.RestoreState() &&
      (g_box_trader.GetBoxData(1, restored_box) ||
       g_box_trader.GetBoxData(0, restored_box)))
   {
      g_exit_mode      = restored_box.exit_mode;
      g_last_operation = "Box state restored";
   }

   //--- A UI-less backtest can never plant a box, so the optional input
   //--- does it once per run.
   if(InpPlantOnStart && !HasActiveTrades())
      PlaceBox();

   if(g_interactive && !CreateButtons())
      return INIT_FAILED;

   CreateIndicators();

   g_last_operation = "Initialized";
   g_last_operation_time = TimeCurrent();

   UpdateStatus();

   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
      !MQLInfoInteger(MQL_TRADE_ALLOWED))
   {
      Print("TestEA: WARNING - Algo Trading is disabled. "
            "The EA will fail to place boxes until it is enabled.");
   }

   Print("CBoxTrader Test EA initialized. Symbol=", g_symbol,
         " Magic=", InpMagicNumber,
         " Tester=", g_is_tester,
         " Interactive=", g_interactive);

   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   //--- Keep the box table on disk so OnInit() can pick it up again.
   g_box_trader.FlushState(true);

   ObjectDelete(0, BUTTON_PLACE_CLOSE);
   ObjectDelete(0, BUTTON_STOP_LOST);
   ObjectDelete(0, BUTTON_PROFIT);
   ObjectDelete(0, BUTTON_BOUNDARY_EXIT);

   ReleaseIndicators();

   Comment("");
   ChartRedraw();

   Print("CBoxTrader Test EA deinitialized. Reason=", reason);
}

void OnTick()
{
   g_box_trader.OnTick();

   //--- A close+place request waits for the box slot to be released.
   if(g_pending_levels_mode >= 0)
   {
      TryPlantPendingLevelsMode();
      g_last_operation_time = TimeCurrent();
   }
   UpdateStatus();
}

void OnChartEvent(const int id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
{
   if(!g_interactive)
      return;

   if(id == CHARTEVENT_OBJECT_CLICK)
   {
      HandleButtonClick(sparam);
      return;
   }

   if(id != CHARTEVENT_KEYDOWN)
      return;

   int key = (int)lparam;

   if(key == KEY_MODE_0 || key == KEY_MODE_0_ALT)
   {
      HandleLevelsModeKey(MODE_0, g_last_mode0_press_ms);
   }
   else if(key == KEY_MODE_1 || key == KEY_MODE_1_ALT)
   {
      HandleLevelsModeKey(MODE_1, g_last_mode1_press_ms);
   }
   else if(key == KEY_MODE_2 || key == KEY_MODE_2_ALT)
   {
      HandleLevelsModeKey(MODE_2, g_last_mode2_press_ms);
   }
   else if(key == KEY_MODE_3 || key == KEY_MODE_3_ALT)
   {
      HandleLevelsModeKey(MODE_3, g_last_mode3_press_ms);
   }
   else if(key == KEY_STOP_LOST)
   {
      if(!IsDebounced(g_last_stop_press_ms))
         HandleExitModeToggle(EXIT_BY_STOP_LOST);
   }
   else if(key == KEY_PROFIT)
   {
      if(!IsDebounced(g_last_profit_press_ms))
         HandleExitModeToggle(EXIT_BY_TARGET_PROFIT);
   }
   else if(key == KEY_BOUNDARY)
   {
      if(!IsDebounced(g_last_boundary_press_ms))
         HandleExitModeToggle(EXIT_BY_BOUNDARY);
   }
}
//+------------------------------------------------------------------++
