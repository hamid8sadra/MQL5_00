
#property strict
#property version   "1.00"
#property description "Manual test harness for CBacktestPositionManager"

// The class under test. No broker orders are sent by this EA.
#include <AdaptiveTrader/CBacktestPositionManager.mqh>

// ------------------------------------------------------------
// Test configuration
// ------------------------------------------------------------

input double InpInitialCapital = 10000.0;
input int    InpSpreadPoints   = 10;
input int    InpMovePoints     = 100;

CBacktestPositionManager g_manager;

ulong  g_trader_id = 101;
ulong  g_config_id = 1001;
double g_volume    = 0.0;
double g_point     = 0.0;
int    g_step      = 0;
bool   g_test_ok   = true;

// ------------------------------------------------------------
// Helpers
// ------------------------------------------------------------

void LogLine(const string message)
{
   Print("[CBPM_TEST] ", message);
}

void LogPrice(const string label, const double value)
{
   LogLine(label + "=" + DoubleToString(value, _Digits));
}

CandleData MakeCandle(const int step, const int offset_points)
{
   CandleData candle;

   double live_bid = 0.0;
   double live_ask = 0.0;

   SymbolInfoDouble(_Symbol, SYMBOL_BID, live_bid);
   SymbolInfoDouble(_Symbol, SYMBOL_ASK, live_ask);

   double spread = (double)InpSpreadPoints * g_point;
   double base   = (live_bid + live_ask) * 0.5;
   double mid    = base + (double)offset_points * g_point;

   candle.symbol      = _Symbol;
   candle.time        = TimeCurrent() + (datetime)(step * PeriodSeconds(_Period));

   candle.open        = mid;
   candle.high        = mid + 2.0 * g_point;
   candle.low         = mid - 2.0 * g_point;
   candle.close       = mid;

   candle.tick_volume = 1;
   candle.real_volume = 0;
   candle.spread      = InpSpreadPoints;

   candle.bid         = mid - spread * 0.5;
   candle.ask         = mid + spread * 0.5;
   candle.has_bid_ask = true;

   return candle;
}

TraderSignal MakeSignal(
   const ENUM_AT_SIGNAL_ACTION action,
   const CandleData &candle,
   const string reason
)
{
   TraderSignal signal;

   signal.trader_id       = g_trader_id;
   signal.config_id       = g_config_id;
   signal.action          = action;
   signal.signal_time     = candle.time;
   signal.requested_price = 0.0;
   signal.stop_loss       = 0.0;
   signal.take_profit     = 0.0;
   signal.volume          = g_volume;
   signal.reason          = reason;

   return signal;
}

TraderSignal NoSignal(const CandleData &candle, const string reason)
{
   return MakeSignal(AT_SIGNAL_NONE, candle, reason);
}

bool FeedCandle(
   const int step,
   const int offset_points,
   const ENUM_AT_SIGNAL_ACTION action,
   const string reason
)
{
   CandleData candle = MakeCandle(step, offset_points);
   TraderSignal signal = MakeSignal(action, candle, reason);

   LogLine("--------------------------------------------------");
   LogLine(
      "STEP=" + IntegerToString(step) +
      " time=" + TimeToString(candle.time, TIME_DATE | TIME_MINUTES) +
      " action=" + EnumToString(signal.action) +
      " reason=" + signal.reason
   );

   LogPrice("CANDLE_BID", candle.bid);
   LogPrice("CANDLE_ASK", candle.ask);
   LogLine("volume=" + DoubleToString(signal.volume, 4));

   g_manager.OnNewCandle(candle, signal);

   LogLine(
      "AFTER_STEP balance=" +
      DoubleToString(g_manager.GetBalance(), 2) +
      " equity=" +
      DoubleToString(g_manager.GetEquity(), 2) +
      " floating=" +
      DoubleToString(g_manager.GetFloatingProfit(), 2) +
      " closed_trades=" +
      IntegerToString(g_manager.GetClosedTradeCount())
   );

   string manager_error = g_manager.GetLastError();
   if(manager_error != "")
      LogLine("MANAGER_LAST_ERROR=" + manager_error);

   return true;
}

void PrintClosedTrades()
{
   int count = g_manager.GetClosedTradeCount();

   LogLine("========== CLOSED TRADES ==========");
   LogLine("closed_trade_count=" + IntegerToString(count));

   for(int i = 0; i < count; i++)
   {
      ClosedTradeInfo trade;

      if(!g_manager.GetClosedTrade(i, trade))
      {
         LogLine("ERROR: GetClosedTrade failed at index=" +
                 IntegerToString(i));
         g_test_ok = false;
         continue;
      }

      LogLine(
         "TRADE[" + IntegerToString(i) + "]" +
         " id=" + IntegerToString((long)trade.trade_id) +
         " direction=" + EnumToString(trade.direction) +
         " volume=" + DoubleToString(trade.volume, 4) +
         " open=" + DoubleToString(trade.open_price, _Digits) +
         " close=" + DoubleToString(trade.close_price, _Digits) +
         " open_time=" + TimeToString(trade.open_time, TIME_DATE | TIME_MINUTES) +
         " close_time=" + TimeToString(trade.close_time, TIME_DATE | TIME_MINUTES) +
         " gross=" + DoubleToString(trade.gross_profit, 2) +
         " commission=" + DoubleToString(trade.commission, 2) +
         " swap=" + DoubleToString(trade.swap, 2) +
         " net=" + DoubleToString(trade.net_profit, 2) +
         " close_reason=" + trade.close_reason
      );
   }
}

void PrintOpenPosition()
{
   PositionInfo position;

   LogLine("========== OPEN POSITION ==========");

   if(!g_manager.GetOpenPosition(position))
   {
      LogLine("OPEN_POSITION=NONE");
      return;
   }

   LogLine("OPEN_POSITION=FOUND");
   LogLine("trader_id=" + IntegerToString((long)position.trader_id));
   LogLine("config_id=" + IntegerToString((long)position.config_id));
   LogLine("symbol=" + position.symbol);
   LogLine("direction=" + EnumToString(position.direction));
   LogLine("volume=" + DoubleToString(position.volume, 4));

   LogPrice("open_price", position.open_price);
   LogPrice("current_price", position.current_price);

   LogLine("open_time=" +
           TimeToString(position.open_time, TIME_DATE | TIME_MINUTES));
   LogLine("floating_profit=" + DoubleToString(position.profit, 2));
   LogLine("is_open=" + (position.is_open ? "true" : "false"));
}

void PrintFinalResult()
{
   BacktestResult result;

   LogLine("========== FINAL RESULT ==========");

   if(!g_manager.GetResult(result))
   {
      LogLine("ERROR: GetResult failed");
      g_test_ok = false;
      return;
   }

   LogLine("config_id=" + IntegerToString((long)result.config_id));
   LogLine("symbol=" + result.symbol);
   LogLine("initial_balance=" + DoubleToString(result.initial_balance, 2));
   LogLine("final_balance=" + DoubleToString(result.final_balance, 2));
   LogLine("final_equity=" + DoubleToString(result.final_equity, 2));
   LogLine("total_profit=" + DoubleToString(result.total_profit, 2));
   LogLine("total_trades=" + IntegerToString(result.total_trades));
   LogLine("winning_trades=" + IntegerToString(result.winning_trades));
   LogLine("losing_trades=" + IntegerToString(result.losing_trades));
   LogLine("expected_payoff=" + DoubleToString(result.expected_payoff, 2));
   LogLine("profit_factor=" + DoubleToString(result.profit_factor, 4));
   LogLine("max_drawdown_money=" + DoubleToString(result.max_drawdown_money, 2));
   LogLine("max_drawdown_percent=" + DoubleToString(result.max_drawdown_percent, 4));
   LogLine("max_consecutive_losses=" + IntegerToString(result.max_consecutive_losses));
   LogLine("win_rate=" + DoubleToString(result.win_rate, 2));
   LogLine("general_unqualified=" + (result.general_unqualified ? "true" : "false"));
   LogLine("contract_breached=" + (result.contract_breached ? "true" : "false"));
   LogLine("qualification=" + EnumToString(result.qualification));
   LogLine("failure_reason=" + result.failure_reason);
}

// ------------------------------------------------------------
// Test scenario
// ------------------------------------------------------------

int OnInit()
{
   LogLine("TEST START");
   LogLine("symbol=" + _Symbol);
   LogLine("timeframe=" + EnumToString(_Period));

   if(!SymbolSelect(_Symbol, true))
   {
      LogLine("FATAL: SymbolSelect failed");
      return INIT_FAILED;
   }

   g_point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);

   if(g_point <= 0.0)
   {
      LogLine("FATAL: Invalid SYMBOL_POINT");
      return INIT_FAILED;
   }

   g_volume = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);

   if(g_volume <= 0.0)
   {
      LogLine("FATAL: Invalid SYMBOL_VOLUME_MIN");
      return INIT_FAILED;
   }

   TraderConfig config;
   config.config_id       = g_config_id;
   config.trader_type     = AT_TRADER_WEIGHTED_PRICE_PDF;
   config.direction       = AT_DIRECTION_BOTH;
   config.symbol          = _Symbol;
   config.timeframe       = _Period;
   config.initial_deposit = InpInitialCapital;
   config.allocated_budget = InpInitialCapital;
   config.parameters      = "";
   config.enabled         = true;

   LogLine("Initializing manager...");
   LogLine("initial_capital=" + DoubleToString(InpInitialCapital, 2));
   LogLine("volume=" + DoubleToString(g_volume, 4));
   LogLine("point=" + DoubleToString(g_point, _Digits));

   if(!g_manager.Initialize(config, InpInitialCapital,1))
   {
      LogLine("FATAL: Manager Initialize failed");
      LogLine("manager_error=" + g_manager.GetLastError());
      return INIT_FAILED;
   }

   // 1. Open BUY at Ask.
   FeedCandle(1, 0, AT_SIGNAL_OPEN_BUY, "TEST_1_OPEN_BUY");

   // 2. Price rises; keep the BUY open.
   FeedCandle(2, InpMovePoints, AT_SIGNAL_NONE, "TEST_2_BUY_MOVES_INTO_PROFIT");

   // 3. Close BUY at Bid. Expected: profitable closed trade.
   FeedCandle(3, InpMovePoints * 2, AT_SIGNAL_CLOSE, "TEST_3_CLOSE_PROFITABLE_BUY");

   // 4. Open SELL at Bid.
   FeedCandle(4, 0, AT_SIGNAL_OPEN_SELL, "TEST_4_OPEN_SELL");

   // 5. Price rises against SELL; keep it open.
   FeedCandle(5, InpMovePoints * 2, AT_SIGNAL_NONE, "TEST_5_SELL_MOVES_INTO_LOSS");

   // 6. Close SELL at Ask. Expected: losing closed trade.
   FeedCandle(6, InpMovePoints * 3, AT_SIGNAL_CLOSE, "TEST_6_CLOSE_LOSING_SELL");

   // 7. Open another BUY; do not close it.
   FeedCandle(7, InpMovePoints, AT_SIGNAL_OPEN_BUY, "TEST_7_OPEN_FINAL_BUY");

   // 8. Last candle: update equity but leave the BUY open.
   FeedCandle(8, InpMovePoints * 2, AT_SIGNAL_NONE, "TEST_8_END_WITH_OPEN_POSITION");

   PrintClosedTrades();
   PrintOpenPosition();
   PrintFinalResult();

   LogLine("========== TEST ASSERTIONS ==========");

   int closed_count = g_manager.GetClosedTradeCount();
   LogLine("ASSERT closed_trade_count_should_equal_2 actual=" +
           IntegerToString(closed_count));

   if(closed_count != 2)
      g_test_ok = false;

   PositionInfo final_position;
   bool has_open_position = g_manager.GetOpenPosition(final_position);

   LogLine("ASSERT open_position_should_exist actual=" +
           (has_open_position ? "true" : "false"));

   if(!has_open_position)
      g_test_ok = false;

   BacktestResult final_result;
   if(g_manager.GetResult(final_result))
   {
      LogLine("ASSERT total_trades_should_equal_2 actual=" +
              IntegerToString(final_result.total_trades));

      if(final_result.total_trades != 2)
         g_test_ok = false;
   }
   else
   {
      g_test_ok = false;
   }

   LogLine(string("TEST_STATUS=") + (g_test_ok ? "CHECKS_PASSED" : "CHECKS_FAILED"));
   LogLine("TEST END - no broker orders were sent");

   return INIT_SUCCEEDED;
}

void OnTick()
{
   // Intentionally empty.
   // This test runs once in OnInit using synthetic candles and signals.
}
