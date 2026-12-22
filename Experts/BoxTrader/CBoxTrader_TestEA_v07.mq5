//+------------------------------------------------------------------+
//| CBoxTrader_TestEA.mq5                                            |
//| Minimal Visual Strategy Tester for CBoxTrader v7                 |
//+------------------------------------------------------------------+
#property strict
#property version "7.00"

#include <BoxTrader\CBoxTrader_v07.mqh>

#property description "Refactored CBoxTrader v7 test EA"

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+

input group "=== CBoxTrader Configuration ==="
input int    InpMagicNumber          = 1234;
input string InpComment              = "";

input group "=== Drawing Settings ==="
input int    InpBoxLevelsLength      = 30;
input int    InpBoxLevelsWidth       = 1;
input int    InpBoxBorderWidth       = 1;
input int    InpBoxFontSize          = 8;
input bool   InpDrawLines            = true;
input bool   InpShowHistory          = true;
input int    InpHistorySize          = 3;

input group "=== Trading Settings ==="
input string InpSymbol               = "";
input double InpLot                  = 0.05;
input double InpLotSlope             = 1.0;
input string InpOpeningFiltersNames  = "";
input string InpClosingFiltersNames  = "";
input int    InpFirstStartPoints     = 100;
input int    InpBoxHeight            = 600;
input int    InpNumberOfPositions    = 4;
input bool   InpBoundaryIncluded     = true;
input double InpPositionsDistanceSlope = 1.0;

input group "=== Box Exit Settings ==="
input EBoxExitMode InpInitialExitMode = EXIT_BY_BOUNDARY;
input double InpBoxStopLost           = 2.0;
input double InpBoxTargetProfit       = 10.0;

input group "=== Indicator Settings ==="
input bool   Show_Trading_Session     = true;

//+------------------------------------------------------------------+
//| Constants                                                        |
//+------------------------------------------------------------------+

#define BUTTON_PLACE_CLOSE   "CBT_TEST_PLACE_CLOSE"
#define BUTTON_STOP_LOST     "CBT_TEST_STOP_LOST"
#define BUTTON_PROFIT        "CBT_TEST_PROFIT"
#define BUTTON_BOUNDARY_EXIT "CBT_TEST_BOUNDARY_EXIT"

#define KEY_B 66
#define KEY_V 86
#define KEY_N 78
#define KEY_M 77

//+------------------------------------------------------------------+
//| Global state                                                     |
//+------------------------------------------------------------------+

CBoxTrader g_box_trader;

string   g_symbol = "";
string   g_last_operation = "Not started";
datetime g_last_operation_time = 0;

ulong g_last_b_press_ms = 0;
ulong g_last_v_press_ms = 0;
ulong g_last_n_press_ms = 0;
ulong g_last_m_press_ms = 0;

EBoxExitMode g_exit_mode = EXIT_BY_BOUNDARY;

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
                      has_box ? "CLOSE" : "PLACE");
      ObjectSetInteger(0, BUTTON_PLACE_CLOSE, OBJPROP_BGCOLOR,
                       has_box ? clrFireBrick : clrForestGreen);
      ObjectSetInteger(0, BUTTON_PLACE_CLOSE, OBJPROP_STATE, false);
   }

   if(ObjectFind(0, BUTTON_STOP_LOST) >= 0)
   {
      ObjectSetString(0, BUTTON_STOP_LOST, OBJPROP_TEXT,
                      stop_lost_on ? "STOP LOSS: ON" : "STOP LOSS: OFF");
      ObjectSetInteger(0, BUTTON_STOP_LOST, OBJPROP_BGCOLOR,
                       stop_lost_on ? clrRed : clrDimGray);
      ObjectSetInteger(0, BUTTON_STOP_LOST, OBJPROP_STATE,
                       stop_lost_on);
   }

   if(ObjectFind(0, BUTTON_PROFIT) >= 0)
   {
      ObjectSetString(0, BUTTON_PROFIT, OBJPROP_TEXT,
                      profit_on ? "PROFIT EXIT: ON" : "PROFIT EXIT: OFF");
      ObjectSetInteger(0, BUTTON_PROFIT, OBJPROP_BGCOLOR,
                       profit_on ? clrDarkGreen : clrDimGray);
      ObjectSetInteger(0, BUTTON_PROFIT, OBJPROP_STATE, profit_on);
   }

   if(ObjectFind(0, BUTTON_BOUNDARY_EXIT) >= 0)
   {
      ObjectSetString(0, BUTTON_BOUNDARY_EXIT, OBJPROP_TEXT,
                      boundary_on ? "BOUNDARY EXIT: ON"
                                  : "BOUNDARY EXIT: OFF");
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
   status += "Box: " + (has_box ? BoxStatusToString(box.box_status)
                                : "NO OPEN BOX") + "\n";
   status += "Open positions: " + IntegerToString(positions) + "\n";
   status += "Pending orders: " + IntegerToString(orders) + "\n";
   status += "Exit mode: " + ExitModeToString(g_exit_mode) + "\n";

   if(has_box)
   {
      status += "Box profit: " + DoubleToString(box.box_profit, 2) + "\n";
      status += "Levels: " + IntegerToString(ArraySize(box.levels)) + "\n";
      status += "Stop-loss: " + DoubleToString(box.box_stop_lost, 2) + "\n";
      status += "Target profit: " +
                DoubleToString(box.box_target_profit, 2) + "\n";
      status += "Box height: " + IntegerToString(box.box_hight) + "\n";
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
   status += "B: PLACE/CLOSE   V: STOP LOSS   N: PROFIT EXIT   M: BOUNDARY EXIT";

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
      InpBoxHeight,
      InpFirstStartPoints,
      InpBoundaryIncluded,
      MODE_0,
      InpPositionsDistanceSlope,
      InpLotSlope,
      g_exit_mode,
      InpBoxStopLost,
      InpBoxTargetProfit
   );

   if(!CreateButtons())
      return INIT_FAILED;

   CreateIndicators();

   g_last_operation = "Initialized";
   g_last_operation_time = TimeCurrent();

   UpdateStatus();

   Print("CBoxTrader Test EA initialized. Symbol=", g_symbol,
         " Magic=", InpMagicNumber);

   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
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
   UpdateStatus();
}

void OnChartEvent(const int id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
{
   if(id == CHARTEVENT_OBJECT_CLICK)
   {
      HandleButtonClick(sparam);
      return;
   }

   if(id != CHARTEVENT_KEYDOWN)
      return;

   int key = (int)lparam;

   if(key == KEY_B)
   {
      if(!IsDebounced(g_last_b_press_ms))
         HandlePlaceClose();
   }
   else if(key == KEY_V)
   {
      if(!IsDebounced(g_last_v_press_ms))
         HandleExitModeToggle(EXIT_BY_STOP_LOST);
   }
   else if(key == KEY_N)
   {
      if(!IsDebounced(g_last_n_press_ms))
         HandleExitModeToggle(EXIT_BY_TARGET_PROFIT);
   }
   else if(key == KEY_M)
   {
      if(!IsDebounced(g_last_m_press_ms))
         HandleExitModeToggle(EXIT_BY_BOUNDARY);
   }
}
//+------------------------------------------------------------------+