//+------------------------------------------------------------------+
//| CBoxTrader_TestEA.mq5                                            |
//| Minimal Visual Strategy Tester for CBoxTrader                   |
//+------------------------------------------------------------------+
#property strict
#property version "4.00"

#include <BoxTrader\CBoxTrader_v03.mqh>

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
input double InpTolerableLoss        = 2.0;
input double InpTargetProfit         = 10.0;
input double InpAutoEmergencyExitPercent = 50.0;

//+------------------------------------------------------------------+
//| Constants                                                        |
//+------------------------------------------------------------------+

#define BUTTON_PLACE_CLOSE "CBT_TEST_PLACE_CLOSE"
#define BUTTON_EMERGENCY   "CBT_TEST_EMERGENCY"
#define BUTTON_PROFIT      "CBT_TEST_PROFIT"
#define BUTTON_AUTO_EMERGENCY "CBT_TEST_AUTO_EMERGENCY"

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
bool g_profit_exit_enabled = false;
bool g_auto_emergency_exit_enabled = false;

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
      case BOX_STATUS_CLOSED_BY_EMERGENCY_EXIT:
         return "CLOSED: EMERGENCY";
      case BOX_STATUS_CLOSED_BY_PROFIT_EXIT:
         return "CLOSED: PROFIT";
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

   if(!CreateButton(BUTTON_EMERGENCY, "EMERGENCY: OFF", 240, 30, 150,
                    clrDimGray))
      return false;

   if(!CreateButton(BUTTON_PROFIT, "PROFIT EXIT: OFF", 400, 30, 150,
                    clrDimGray))
      return false;

   if(!CreateButton(BUTTON_AUTO_EMERGENCY, "AUTO EMERGENCY: OFF", 560, 30,
                    180, clrDimGray))
      return false;

   UpdateButtons();
   return true;
}

void UpdateButtons()
{
   SBoxData box;
   bool has_box = GetCurrentBox(box);

   bool emergency_on = has_box && box.emergency_exit;
   bool profit_on = g_profit_exit_enabled;
   bool auto_emergency_on = g_auto_emergency_exit_enabled;

   if(ObjectFind(0, BUTTON_PLACE_CLOSE) >= 0)
   {
      ObjectSetString(0, BUTTON_PLACE_CLOSE, OBJPROP_TEXT,
                      has_box ? "CLOSE" : "PLACE");
      ObjectSetInteger(0, BUTTON_PLACE_CLOSE, OBJPROP_BGCOLOR,
                       has_box ? clrFireBrick : clrForestGreen);
      ObjectSetInteger(0, BUTTON_PLACE_CLOSE, OBJPROP_STATE, false);
   }

   if(ObjectFind(0, BUTTON_EMERGENCY) >= 0)
   {
      ObjectSetString(0, BUTTON_EMERGENCY, OBJPROP_TEXT,
                      emergency_on ? "EMERGENCY: ON" : "EMERGENCY: OFF");
      ObjectSetInteger(0, BUTTON_EMERGENCY, OBJPROP_BGCOLOR,
                       emergency_on ? clrRed : clrDimGray);
      ObjectSetInteger(0, BUTTON_EMERGENCY, OBJPROP_STATE,
                       emergency_on);
   }

   if(ObjectFind(0, BUTTON_PROFIT) >= 0)
   {
      ObjectSetString(0, BUTTON_PROFIT, OBJPROP_TEXT,
                      profit_on ? "PROFIT EXIT: ON" : "PROFIT EXIT: OFF");
      ObjectSetInteger(0, BUTTON_PROFIT, OBJPROP_BGCOLOR,
                       profit_on ? clrDarkGreen : clrDimGray);
      ObjectSetInteger(0, BUTTON_PROFIT, OBJPROP_STATE, profit_on);
   }

   if(ObjectFind(0, BUTTON_AUTO_EMERGENCY) >= 0)
   {
      ObjectSetString(0, BUTTON_AUTO_EMERGENCY, OBJPROP_TEXT,
                      auto_emergency_on ? "AUTO EMERGENCY: ON"
                                        : "AUTO EMERGENCY: OFF");
      ObjectSetInteger(0, BUTTON_AUTO_EMERGENCY, OBJPROP_BGCOLOR,
                       auto_emergency_on ? clrDarkOrange : clrDimGray);
      ObjectSetInteger(0, BUTTON_AUTO_EMERGENCY, OBJPROP_STATE,
                       auto_emergency_on);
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
      status += "Emergency exit: " + (box.emergency_exit ? "ON" : "OFF") + "\n";
      status += "Tolerable loss: " + DoubleToString(box.tolerable_loss, 2) + "\n";
      status += "Profit exit: " + (box.profit_exit ? "ON" : "OFF") + "\n";
      status += "Target profit: " + DoubleToString(box.target_profit, 2) + "\n";
      status += "Auto emergency: " +
                (box.auto_emergency_exit ? "ON" : "OFF") + "\n";
      status += "Auto threshold: " +
                DoubleToString(box.auto_emergency_exit_percent, 1) + "%\n";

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
   status += "B: PLACE/CLOSE   V: EMERGENCY   N: PROFIT EXIT   M: AUTO EMERGENCY";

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
         false,                  // emergency_exit initially OFF
         InpTolerableLoss,
         g_profit_exit_enabled,
         InpTargetProfit,
         g_auto_emergency_exit_enabled,
         InpAutoEmergencyExitPercent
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
      false,
      InpTolerableLoss,
      g_profit_exit_enabled,
      InpTargetProfit,
      g_auto_emergency_exit_enabled,
      InpAutoEmergencyExitPercent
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

void HandleEmergencyToggle()
{
   if(!HasActiveTrades())
   {
      Print("TestEA: Emergency exit requires an open box.");
      return;
   }

   bool enabled = g_box_trader.ToggleEmergencyExit();
   Print("TestEA: Emergency exit ", enabled ? "ON" : "OFF");
   g_last_operation = enabled ? "Emergency exit enabled"
                              : "Emergency exit disabled";
   g_last_operation_time = TimeCurrent();
   UpdateStatus();
}

void HandleProfitToggle()
{
   g_profit_exit_enabled = !g_profit_exit_enabled;

   SBoxData box;
   if(GetCurrentBox(box) && box.profit_exit != g_profit_exit_enabled)
      g_box_trader.ToggleProfitExit();

   Print("TestEA: Profit exit ", g_profit_exit_enabled ? "ON" : "OFF");
   g_last_operation = g_profit_exit_enabled ? "Profit exit enabled"
                                            : "Profit exit disabled";
   g_last_operation_time = TimeCurrent();
   UpdateStatus();
}

void HandleAutoEmergencyToggle()
{
   g_auto_emergency_exit_enabled = !g_auto_emergency_exit_enabled;

   // Apply immediately to the currently open box as well as future boxes.
   g_box_trader.SetAutoEmergencyExit(g_auto_emergency_exit_enabled);

   Print("TestEA: Auto emergency exit ",
         g_auto_emergency_exit_enabled ? "ON" : "OFF");
   g_last_operation = g_auto_emergency_exit_enabled
                      ? "Auto emergency exit enabled"
                      : "Auto emergency exit disabled";
   g_last_operation_time = TimeCurrent();
   UpdateStatus();
}

void HandleButtonClick(const string name)
{
   if(name == BUTTON_PLACE_CLOSE)
      HandlePlaceClose();
   else if(name == BUTTON_EMERGENCY)
      HandleEmergencyToggle();
   else if(name == BUTTON_PROFIT)
      HandleProfitToggle();
   else if(name == BUTTON_AUTO_EMERGENCY)
      HandleAutoEmergencyToggle();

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
   ObjectDelete(0, BUTTON_EMERGENCY);
   ObjectDelete(0, BUTTON_PROFIT);
   ObjectDelete(0, BUTTON_AUTO_EMERGENCY);
   Comment("");
   ChartRedraw();

   Print("CBoxTrader Test EA deinitialized. Reason=", reason);
}

void OnTick()
{
   // The class now owns box tracking and both automatic exit mechanisms.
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
         HandleEmergencyToggle();
   }
   else if(key == KEY_N)
   {
      if(!IsDebounced(g_last_n_press_ms))
         HandleProfitToggle();
   }
   else if(key == KEY_M)
   {
      if(!IsDebounced(g_last_m_press_ms))
         HandleAutoEmergencyToggle();
   }
}
//+------------------------------------------------------------------+
