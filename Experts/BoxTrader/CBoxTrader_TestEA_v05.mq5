//+------------------------------------------------------------------+
//| CBoxTrader_TestEA.mq5                                            |
//| Minimal Visual Strategy Tester for CBoxTrader                   |
//+------------------------------------------------------------------+
#property strict
#property version "5.00"

#include <BoxTrader\CBoxTrader_v04.mqh>

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+

input group "=== CBoxTrader Configuration ==="
input int    InpMagicNumber          = 1234;
input string InpComment              = "";

input group "=== Drawing Settings ==="
input int    InpBoxLevelsLength      = 50;
input int    InpBoxLevelsWidth       = 1;
input int    InpBoxBorderWidth       = 1;
input int    InpBoxFontSize          = 8;
input bool   InpDrawLines            = true;
input bool   InpCreateBoxDataArray   = false;

input group "=== Trading Settings ==="
input string InpSymbol               = "";       // Empty = chart symbol
input double InpLot                  = 0.05;
input double InpLotSlope             = 1.0;
input string InpFiltersNames         = "";
input string InpFiltersValues        = "";

enum ENUM_BOX_PLACEMENT
{
   BOX_EXPLICIT_PRICES = 0,
   BOX_RELATIVE_TO_MARKET = 1
};

input ENUM_BOX_PLACEMENT InpPlacement = BOX_RELATIVE_TO_MARKET;
input double InpBuyStartPrice        = 0.0;
input double InpSellStartPrice       = 0.0;
input int    InpFirstStartPoints     = 100;
input int    InpDistancePoints       = 200;
input double InpPositionsDistanceSlope = 1.0;
input int    InpNumberOfPositions    = 5;

input group "=== Box Exit Settings ==="
input double InpBoxStopLost           = 2.0;
input double InpBoxTargetProfit       = 10.0;


//+------------------------------------------------------------------+
//| Constants                                                        |
//+------------------------------------------------------------------+

#define BUTTON_PLACE_CLOSE "CBT_TEST_PLACE_CLOSE"
#define BUTTON_STOP_LOST   "CBT_TEST_STOP_LOST"
#define BUTTON_PROFIT      "CBT_TEST_PROFIT"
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

// These switches persist across boxes for the lifetime of the EA.
bool g_stop_lost_exit_enabled = false;
bool g_profit_exit_enabled = false;
bool g_boundary_exit_enabled = false;

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+

bool GetCurrentBox(SBoxData &box)
{
   return g_box_trader.GetBoxData(box);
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
         position_count++;
   }

   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      ulong ticket = OrderGetTicket(i);
      if(ticket == 0)
         continue;

      if((int)OrderGetInteger(ORDER_MAGIC) == InpMagicNumber &&
         OrderGetString(ORDER_SYMBOL) == g_symbol)
         order_count++;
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
      default:
         return "NULL";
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

   if(!CreateButton(BUTTON_BOUNDARY_EXIT, "BOUNDARY EXIT: OFF", 560, 30,
                    180, clrDimGray))
      return false;

   UpdateButtons();
   return true;
}

void UpdateButtons()
{
   SBoxData box;
   bool has_box = GetCurrentBox(box);

   bool stop_lost_on = g_stop_lost_exit_enabled;
   bool profit_on = g_profit_exit_enabled;
   bool boundary_exit_on = g_boundary_exit_enabled;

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
                      boundary_exit_on ? "BOUNDARY EXIT: ON"
                                        : "BOUNDARY EXIT: OFF");
      ObjectSetInteger(0, BUTTON_BOUNDARY_EXIT, OBJPROP_BGCOLOR,
                       boundary_exit_on ? clrDarkOrange : clrDimGray);
      ObjectSetInteger(0, BUTTON_BOUNDARY_EXIT, OBJPROP_STATE,
                       boundary_exit_on);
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
      operation_time = TimeToString(g_last_operation_time,
                                    TIME_DATE | TIME_SECONDS);

   string status = "CBoxTrader Test EA\n";
   status += "------------------------------\n";
   status += "Symbol: " + g_symbol + "\n";
   status += "Magic: " + IntegerToString(InpMagicNumber) + "\n";
   status += "Box: " + (has_box ? BoxStatusToString(box.box_status)
                                : "NO OPEN BOX") + "\n";
   status += "Open positions: " + IntegerToString(positions) + "\n";
   status += "Pending orders: " + IntegerToString(orders) + "\n";

   if(has_box)
   {
      status += "Box profit: " + DoubleToString(box.box_profit, 2) + "\n";
      status += "Buy levels: " + IntegerToString(ArraySize(box.buy)) + "\n";
      status += "Sell levels: " + IntegerToString(ArraySize(box.sell)) + "\n";
      status += "Stop-loss exit: " + (box.stop_lost_exit ? "ON" : "OFF") + "\\n";
      status += "Box stop-loss: " + DoubleToString(box.box_stop_lost, 2) + "\\n";
      status += "Target-profit exit: " + (box.target_profit_exit ? "ON" : "OFF") + "\\n";
      status += "Box target profit: " + DoubleToString(box.box_target_profit, 2) + "\\n";
      status += "Boundary exit: " + (box.boundary_exit ? "ON" : "OFF") + "\\n";
      status += "Upper boundary: " + DoubleToString(box.boundary_upper_price, digits) + "\\n";
      status += "Lower boundary: " + DoubleToString(box.boundary_lower_price, digits) + "\\n";

      double buy_levels[];
      double sell_levels[];

      if(g_box_trader.GetBuyLevels(buy_levels) &&
         g_box_trader.GetSellLevels(sell_levels))
      {
         status += "First sell: " +
                   DoubleToString(sell_levels[0], digits) + "\n";
         status += "First buy: " +
                   DoubleToString(buy_levels[0], digits) + "\n";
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
   if(InpPlacement == BOX_EXPLICIT_PRICES)
   {
      return g_box_trader.PlantPositions(
         g_symbol,
         InpLot,
         InpFiltersNames,
         InpBuyStartPrice,
         InpSellStartPrice,
         InpDistancePoints,
         InpNumberOfPositions,
         InpFiltersValues,
         InpPositionsDistanceSlope,
         InpLotSlope,
         g_stop_lost_exit_enabled,
         InpBoxStopLost,
         g_profit_exit_enabled,
         InpBoxTargetProfit,
         g_boundary_exit_enabled
      );
   }

   return g_box_trader.PlantPositions(
      g_symbol,
      InpLot,
      InpFiltersNames,
      InpFirstStartPoints,
      InpDistancePoints,
      InpNumberOfPositions,
      InpFiltersValues,
      InpPositionsDistanceSlope,
      InpLotSlope,
      g_stop_lost_exit_enabled,
      InpBoxStopLost,
      g_profit_exit_enabled,
      InpBoxTargetProfit,
      g_boundary_exit_enabled
   );
}

//+------------------------------------------------------------------+
//| User actions                                                     |
//+------------------------------------------------------------------+

void HandlePlaceClose()
{
   if(HasActiveTrades())
   {
      Print("TestEA: Manual close requested.");
      g_box_trader.CloseAllPositionsAndRemoveOrders();
      g_last_operation = "Manual CLOSE requested";
   }
   else
   {
      if(PlaceBox())
      {
         g_last_operation = "PLACE accepted";
         Print("TestEA: Box placed.");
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

void HandleStopLostToggle()
{
   // Keep this setting across box closures and apply it to future boxes.
   g_stop_lost_exit_enabled = !g_stop_lost_exit_enabled;

   // If a box is open, synchronize its setting with the persistent switch.
   SBoxData box;
   if(GetCurrentBox(box) &&
      box.stop_lost_exit != g_stop_lost_exit_enabled)
      g_box_trader.ToggleStopLostExit();

   Print("TestEA: Stop-loss exit ",
         g_stop_lost_exit_enabled ? "ON" : "OFF");
   g_last_operation = g_stop_lost_exit_enabled
                      ? "Stop-loss exit enabled"
                      : "Stop-loss exit disabled";
   g_last_operation_time = TimeCurrent();
   UpdateStatus();
}

void HandleProfitToggle()
{
   g_profit_exit_enabled = !g_profit_exit_enabled;

   SBoxData box;
   if(GetCurrentBox(box) && box.target_profit_exit != g_profit_exit_enabled)
      g_box_trader.ToggleProfitExit();

   Print("TestEA: Profit exit ", g_profit_exit_enabled ? "ON" : "OFF");
   g_last_operation = g_profit_exit_enabled ? "Profit exit enabled"
                                            : "Profit exit disabled";
   g_last_operation_time = TimeCurrent();
   UpdateStatus();
}

void HandleBoundaryExitToggle()
{
   g_boundary_exit_enabled = !g_boundary_exit_enabled;

   // Apply to the current box and retain the setting for future boxes.
   if(HasActiveTrades())
      g_box_trader.ToggleBoundaryExit();

   Print("TestEA: Boundary exit ",
         g_boundary_exit_enabled ? "ON" : "OFF");
   g_last_operation = g_boundary_exit_enabled
                      ? "Boundary exit enabled"
                      : "Boundary exit disabled";
   g_last_operation_time = TimeCurrent();
   UpdateStatus();
}

void HandleButtonClick(const string name)
{
   if(name == BUTTON_PLACE_CLOSE)
      HandlePlaceClose();
   else if(name == BUTTON_STOP_LOST)
      HandleStopLostToggle();
   else if(name == BUTTON_PROFIT)
      HandleProfitToggle();
   else if(name == BUTTON_BOUNDARY_EXIT)
      HandleBoundaryExitToggle();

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

   g_box_trader.OnCreate(
      InpMagicNumber,
      InpComment,
      InpBoxLevelsLength,
      InpBoxLevelsWidth,
      InpBoxBorderWidth,
      InpBoxFontSize,
      InpDrawLines,
      InpCreateBoxDataArray
   );

   if(!CreateButtons())
      return INIT_FAILED;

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
   Comment("");
   ChartRedraw();

   Print("CBoxTrader Test EA deinitialized. Reason=", reason);
}

void OnTick()
{
   // The class now owns box tracking and automatic exit handling.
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
         HandleStopLostToggle();
   }
   else if(key == KEY_N)
   {
      if(!IsDebounced(g_last_n_press_ms))
         HandleProfitToggle();
   }
   else if(key == KEY_M)
   {
      if(!IsDebounced(g_last_m_press_ms))
         HandleBoundaryExitToggle();
   }
}
//+------------------------------------------------------------------+
