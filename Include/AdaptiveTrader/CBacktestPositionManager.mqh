
#ifndef ADAPTIVE_TRADER_BACKTEST_POSITION_MANAGER_MQH
#define ADAPTIVE_TRADER_BACKTEST_POSITION_MANAGER_MQH

#include <AdaptiveTrader/AdaptiveTrader_Common.mqh>

// Historical trade simulator. Never sends broker orders.
class CBacktestPositionManager
{
private:
   TraderConfig    m_config;
   PositionInfo    m_position;
   ClosedTradeInfo m_trades[];

   double   m_initial_balance;
   double   m_balance;
   double   m_equity;
   double   m_floating_profit;

   double   m_peak_equity;
   double   m_current_drawdown_percent;
   double   m_max_drawdown_money;
   double   m_max_drawdown_percent;

   double   m_gross_profit;
   double   m_gross_loss;
   double   m_sum_trade_profit;
   double   m_max_single_loss;
   double   m_total_holding_seconds;

   double   m_custom_criterion;
   double   m_complex_criterion;

   int      m_winning_trades;
   int      m_losing_trades;
   int      m_max_consecutive_losses;
   int      m_current_consecutive_losses;

   datetime m_test_start;
   datetime m_test_end;
   datetime m_last_candle_time;

   double   m_returns[];
   int      m_return_count;

   bool     m_initialized;
   string   m_last_error;

   // ---------------------------------------------------------
   // Safe numeric helpers
   // ---------------------------------------------------------

   double SafeDivide(const double numerator,
                     const double denominator,
                     const double fallback = 0.0)
   {
      if(!MathIsValidNumber(numerator) ||
         !MathIsValidNumber(denominator) ||
         MathAbs(denominator) < 1.0e-12)
         return fallback;

      double result = numerator / denominator;

      if(!MathIsValidNumber(result))
         return fallback;

      return result;
   }

   double SafeNumber(const double value,
                     const double fallback = 0.0)
   {
      return MathIsValidNumber(value) ? value : fallback;
   }

   bool IsValidPrice(const double price)
   {
      return MathIsValidNumber(price) && price > 0.0;
   }

   // ---------------------------------------------------------
   // Market price resolution
   // ---------------------------------------------------------

   bool GetCandlePrices(const CandleData &candle,
                        double &bid,
                        double &ask)
   {
      bid = 0.0;
      ask = 0.0;

      if(candle.has_bid_ask &&
         IsValidPrice(candle.bid) &&
         IsValidPrice(candle.ask) &&
         candle.ask >= candle.bid)
      {
         bid = candle.bid;
         ask = candle.ask;
         return true;
      }

      double point = 0.0;

      if(!SymbolInfoDouble(candle.symbol,
                           SYMBOL_POINT, point) ||
         point <= 0.0)
      {
         m_last_error = "Cannot obtain symbol point size";
         return false;
      }

      // Fallback: approximate a symmetric spread around close.
      // This is not a substitute for historical Bid/Ask data.
      double spread_points = (double)candle.spread;

      if(spread_points < 0.0)
         spread_points = 0.0;

      double half_spread = spread_points * point * 0.5;

      bid = candle.close - half_spread;
      ask = candle.close + half_spread;

      if(!IsValidPrice(bid) ||
         !IsValidPrice(ask) ||
         ask < bid)
      {
         m_last_error = "Invalid derived Bid/Ask prices";
         return false;
      }

      return true;
   }

   // ---------------------------------------------------------
   // Account-currency profit calculation
   // ---------------------------------------------------------

   bool CalculateProfit(const ENUM_AT_TRADE_DIRECTION direction,
                        const double volume,
                        const double open_price,
                        const double close_price,
                        const string symbol,
                        double &profit)
   {
      profit = 0.0;

      if(volume <= 0.0 ||
         !IsValidPrice(open_price) ||
         !IsValidPrice(close_price))
      {
         m_last_error = "Invalid volume or trade price";
         return false;
      }

      ENUM_ORDER_TYPE order_type;

      if(direction == AT_DIRECTION_BUY)
         order_type = ORDER_TYPE_BUY;
      else if(direction == AT_DIRECTION_SELL)
         order_type = ORDER_TYPE_SELL;
      else
      {
         m_last_error = "Invalid position direction";
         return false;
      }

      ResetLastError();

      if(!OrderCalcProfit(order_type,
                          symbol,
                          volume,
                          open_price,
                          close_price,
                          profit))
      {
         m_last_error = StringFormat(
            "OrderCalcProfit failed. Error=%d",
            GetLastError()
         );

         return false;
      }

      if(!MathIsValidNumber(profit))
      {
         profit = 0.0;
         m_last_error = "Invalid calculated profit";
         return false;
      }

      return true;
   }

   // ---------------------------------------------------------
   // Equity and drawdown
   // ---------------------------------------------------------

   bool UpdateEquity(const CandleData &candle)
   {
      double floating = 0.0;

      if(m_position.is_open)
      {
         double bid, ask;

         if(!GetCandlePrices(candle, bid, ask))
            return false;

         double mark_price =
            (m_position.direction == AT_DIRECTION_BUY)
            ? bid : ask;

         if(!CalculateProfit(m_position.direction,
                             m_position.volume,
                             m_position.open_price,
                             mark_price,
                             m_position.symbol,
                             floating))
            return false;

         m_position.current_price = mark_price;
         m_position.profit = floating;
      }

      m_floating_profit = floating;
      m_equity = m_balance + m_floating_profit;

      if(!MathIsValidNumber(m_equity))
      {
         m_last_error = "Invalid equity";
         return false;
      }

      if(m_equity > m_peak_equity)
         m_peak_equity = m_equity;

      double drawdown = m_peak_equity - m_equity;

      if(drawdown < 0.0)
         drawdown = 0.0;

      m_current_drawdown_percent =
         SafeDivide(drawdown * 100.0, m_peak_equity);

      if(drawdown > m_max_drawdown_money)
         m_max_drawdown_money = drawdown;

      if(m_current_drawdown_percent > m_max_drawdown_percent)
         m_max_drawdown_percent = m_current_drawdown_percent;

      // One return observation per successfully processed candle.
      double previous_equity = m_equity;

      // The previous equity is reconstructed from the last stored
      // observation below, rather than from the current candle.
      if(m_return_count == 0)
      {
         ArrayResize(m_returns, 1);
         m_returns[0] = 0.0;
         m_return_count = 1;
      }
      else
      {
         // m_equity before this candle is saved in m_last_equity.
         double change = m_equity - m_last_equity;
         double r = SafeDivide(change, m_last_equity);

         ArrayResize(m_returns, m_return_count + 1);
         m_returns[m_return_count] = SafeNumber(r);
         m_return_count++;
      }

      m_last_equity = previous_equity;
      return true;
   }

   // ---------------------------------------------------------
   // Trade execution simulation
   // ---------------------------------------------------------

   bool OpenPosition(const CandleData &candle,
                     const TraderSignal &signal)
   {
      if(m_position.is_open)
         return false;

      if(signal.trader_id != m_trader_id ||
         signal.config_id != m_config.config_id)
      {
         m_last_error = "Signal identity mismatch";
         return false;
      }

      if(signal.action != AT_SIGNAL_OPEN_BUY &&
         signal.action != AT_SIGNAL_OPEN_SELL)
         return false;

      if(!MathIsValidNumber(signal.volume) ||
         signal.volume <= 0.0)
      {
         m_last_error = "Invalid signal volume";
         return false;
      }

      double volume_min = 0.0;
      double volume_max = 0.0;
      double volume_step = 0.0;

      if(!SymbolInfoDouble(candle.symbol,
                           SYMBOL_VOLUME_MIN, volume_min) ||
         !SymbolInfoDouble(candle.symbol,
                           SYMBOL_VOLUME_MAX, volume_max) ||
         !SymbolInfoDouble(candle.symbol,
                           SYMBOL_VOLUME_STEP, volume_step))
      {
         m_last_error = "Cannot obtain symbol volume limits";
         return false;
      }

      if(signal.volume < volume_min ||
         signal.volume > volume_max ||
         volume_step <= 0.0)
      {
         m_last_error = "Volume outside symbol limits";
         return false;
      }

      double volume_steps =
         (signal.volume - volume_min) / volume_step;

      if(MathAbs(volume_steps - MathRound(volume_steps)) > 1.0e-7)
      {
         m_last_error = "Volume does not match symbol step";
         return false;
      }

      double bid, ask;

      if(!GetCandlePrices(candle, bid, ask))
         return false;

      ENUM_AT_TRADE_DIRECTION direction;
      double entry_price;

      if(signal.action == AT_SIGNAL_OPEN_BUY)
      {
         direction = AT_DIRECTION_BUY;
         entry_price = ask;
      }
      else
      {
         direction = AT_DIRECTION_SELL;
         entry_price = bid;
      }

      ZeroMemory(m_position);

      m_position.ticket = 0;
      m_position.position_identifier = 0;
      m_position.trader_id = m_trader_id;
      m_position.config_id = m_config.config_id;
      m_position.magic_number = 0;
      m_position.symbol = candle.symbol;
      m_position.comment = "BACKTEST";
      m_position.direction = direction;
      m_position.volume = signal.volume;
      m_position.open_price = entry_price;
      m_position.current_price = entry_price;
      m_position.stop_loss = signal.stop_loss;
      m_position.take_profit = signal.take_profit;
      m_position.open_time = candle.time;
      m_position.profit = 0.0;
      m_position.swap = 0.0;
      m_position.commission = 0.0;
      m_position.is_open = true;

      return true;
   }

   bool ClosePosition(const CandleData &candle,
                      const string reason)
   {
      if(!m_position.is_open)
         return false;

      double bid, ask;

      if(!GetCandlePrices(candle, bid, ask))
         return false;

      double exit_price =
         (m_position.direction == AT_DIRECTION_BUY)
         ? bid : ask;

      double gross_profit = 0.0;

      if(!CalculateProfit(m_position.direction,
                          m_position.volume,
                          m_position.open_price,
                          exit_price,
                          m_position.symbol,
                          gross_profit))
         return false;

      int count = ArraySize(m_trades);

      if(ArrayResize(m_trades, count + 1) != count + 1)
      {
         m_last_error = "Cannot allocate closed-trade record";
         return false;
      }

      ClosedTradeInfo trade;
      ZeroMemory(trade);

      trade.trade_id = (ulong)(count + 1);
      trade.position_identifier = trade.trade_id;
      trade.trader_id = m_trader_id;
      trade.config_id = m_config.config_id;
      trade.symbol = m_position.symbol;
      trade.direction = m_position.direction;
      trade.volume = m_position.volume;
      trade.open_price = m_position.open_price;
      trade.close_price = exit_price;
      trade.open_time = m_position.open_time;
      trade.close_time = candle.time;
      trade.gross_profit = gross_profit;

      // Historical commission/swap are unavailable in this contract.
      trade.commission = 0.0;
      trade.swap = 0.0;
      trade.net_profit =
         trade.gross_profit - trade.commission + trade.swap;
      trade.close_reason = reason;

      m_trades[count] = trade;

      m_balance += trade.net_profit;
      m_sum_trade_profit += trade.net_profit;

      if(trade.net_profit > 0.0)
      {
         m_gross_profit += trade.net_profit;
         m_winning_trades++;
         m_current_consecutive_losses = 0;
      }
      else if(trade.net_profit < 0.0)
      {
         m_gross_loss += -trade.net_profit;
         m_losing_trades++;
         m_current_consecutive_losses++;

         if(m_current_consecutive_losses >
            m_max_consecutive_losses)
            m_max_consecutive_losses =
               m_current_consecutive_losses;

         if(-trade.net_profit > m_max_single_loss)
            m_max_single_loss = -trade.net_profit;
      }
      else
      {
         // A zero-profit trade is neither a win nor a loss.
         m_current_consecutive_losses = 0;
      }

      double duration =
         (double)(trade.close_time - trade.open_time);

      if(duration > 0.0)
         m_total_holding_seconds += duration;

      m_position.is_open = false;
      m_position.profit = 0.0;
      m_position.swap = 0.0;
      m_position.commission = 0.0;

      return true;
   }

   // ---------------------------------------------------------
   // Performance metrics
   // ---------------------------------------------------------

   double CalculateSharpeRatio()
   {
      if(m_return_count < 2)
         return 0.0;

      double sum = 0.0;

      for(int i = 1; i < m_return_count; i++)
         sum += m_returns[i];

      int n = m_return_count - 1;
      double mean = sum / n;
      double variance = 0.0;

      for(int i = 1; i < m_return_count; i++)
      {
         double d = m_returns[i] - mean;
         variance += d * d;
      }

      variance /= n;

      if(variance <= 1.0e-20)
         return 0.0;

      // Per-candle Sharpe annualization is deliberately omitted.
      // The value is comparable only across the same data interval
      // and candle frequency.
      return SafeNumber(mean / MathSqrt(variance));
   }

   double CalculateProfitFactor()
   {
      if(m_gross_loss > 0.0)
         return SafeDivide(m_gross_profit, m_gross_loss);

      // Fixed finite sentinel when there are profits but no losses.
      if(m_gross_profit > 0.0)
         return 999999.0;

      return 0.0;
   }

   double CalculateRecoveryFactor()
   {
      double net_profit = m_balance - m_initial_balance;

      if(m_max_drawdown_money > 0.0)
         return SafeDivide(net_profit, m_max_drawdown_money);

      if(net_profit > 0.0)
         return 999999.0;

      return 0.0;
   }

   double CalculateAverageTradesPerDay()
   {
      int count = ArraySize(m_trades);

      if(count == 0 || m_test_end <= m_test_start)
         return 0.0;

      double days =
         (double)(m_test_end - m_test_start) / 86400.0;

      if(days < 1.0)
         days = 1.0;

      return SafeDivide((double)count, days);
   }

   void UpdateCustomCriteria()
   {
      double net_profit = m_balance - m_initial_balance;

      m_custom_criterion =
         SafeDivide(net_profit * 100.0, m_initial_balance);

      double pf = CalculateProfitFactor();
      double recovery = CalculateRecoveryFactor();
      double sharpe = CalculateSharpeRatio();

      // Finite, deterministic composite score.
      // Profit factor is capped to prevent a no-loss sentinel
      // from dominating the score.
      if(pf > 100.0)
         pf = 100.0;

      if(recovery > 100.0)
         recovery = 100.0;

      m_complex_criterion =
         MathMax(0.0, pf) *
         MathMax(0.0, recovery) *
         MathMax(0.0, 1.0 + sharpe);
   }

   ulong m_trader_id;
   double m_last_equity;

public:
   CBacktestPositionManager()
   {
      Reset();
   }

   void Reset()
   {
      ZeroMemory(m_config);
      ZeroMemory(m_position);

      ArrayResize(m_trades, 0);
      ArrayResize(m_returns, 0);

      m_initial_balance = 0.0;
      m_balance = 0.0;
      m_equity = 0.0;
      m_floating_profit = 0.0;
      m_peak_equity = 0.0;
      m_last_equity = 0.0;

      m_current_drawdown_percent = 0.0;
      m_max_drawdown_money = 0.0;
      m_max_drawdown_percent = 0.0;

      m_gross_profit = 0.0;
      m_gross_loss = 0.0;
      m_sum_trade_profit = 0.0;
      m_max_single_loss = 0.0;
      m_total_holding_seconds = 0.0;

      m_custom_criterion = 0.0;
      m_complex_criterion = 0.0;

      m_winning_trades = 0;
      m_losing_trades = 0;
      m_max_consecutive_losses = 0;
      m_current_consecutive_losses = 0;

      m_test_start = 0;
      m_test_end = 0;
      m_last_candle_time = 0;
      m_return_count = 0;

      m_trader_id = 0;
      m_initialized = false;
      m_last_error = "";
   }

   bool Initialize(const TraderConfig &config,
                   const double initial_balance,
                   const ulong trader_id)
   {
      Reset();

      if(initial_balance <= 0.0 ||
         !MathIsValidNumber(initial_balance))
      {
         m_last_error = "Initial balance must be positive";
         return false;
      }

      if(trader_id == 0 || config.symbol == "")
      {
         m_last_error = "Trader ID and symbol are required";
         return false;
      }

      if(!SymbolSelect(config.symbol, true))
      {
         m_last_error = "Cannot select backtest symbol";
         return false;
      }

      m_config = config;
      m_trader_id = trader_id;

      m_initial_balance = initial_balance;
      m_balance = initial_balance;
      m_equity = initial_balance;
      m_last_equity = initial_balance;
      m_peak_equity = initial_balance;

      m_initialized = true;
      return true;
   }

   // Process signal first, then mark the account to market.
   bool OnNewCandle(const CandleData &candle,
                    const TraderSignal &signal)
   {
      if(!m_initialized)
      {
         m_last_error = "Manager is not initialized";
         return false;
      }

      if(candle.symbol != m_config.symbol ||
         candle.time <= 0)
      {
         m_last_error = "Candle symbol or time is invalid";
         return false;
      }

      if(m_last_candle_time != 0 &&
         candle.time <= m_last_candle_time)
      {
         m_last_error = "Duplicate or out-of-order candle";
         return false;
      }

      if(m_test_start == 0)
         m_test_start = candle.time;

      m_test_end = candle.time;

      bool operation_ok = true;

      if(signal.action != AT_SIGNAL_NONE)
      {
         if(signal.trader_id != m_trader_id ||
            signal.config_id != m_config.config_id)
         {
            m_last_error = "Signal identity mismatch";
            operation_ok = false;
         }
         else if(signal.action == AT_SIGNAL_OPEN_BUY ||
                 signal.action == AT_SIGNAL_OPEN_SELL)
         {
            if(!m_position.is_open)
               operation_ok = OpenPosition(candle, signal);
         }
         else if(signal.action == AT_SIGNAL_CLOSE)
         {
            if(m_position.is_open)
               operation_ok = ClosePosition(candle, "SIGNAL");
         }
         else
         {
            m_last_error = "Unsupported signal action";
            operation_ok = false;
         }
      }

      if(!operation_ok)
         return false;

      if(!UpdateEquity(candle))
         return false;

      m_last_candle_time = candle.time;
      UpdateCustomCriteria();

      return true;
   }

   bool GetPositionState(TraderPositionState &state)
   {
      ZeroMemory(state);

      state.has_open_position = m_position.is_open;
      state.trader_id = m_trader_id;

      if(m_position.is_open)
      {
         state.position_ticket = m_position.ticket;
         state.direction = m_position.direction;
         state.volume = m_position.volume;
         state.open_price = m_position.open_price;
         state.current_price = m_position.current_price;
         state.open_time = m_position.open_time;
      }

      return m_initialized;
   }

   bool GetOpenPosition(PositionInfo &position)
   {
      position = m_position;
      return m_initialized && m_position.is_open;
   }

   int GetClosedTradeCount()
   {
      return ArraySize(m_trades);
   }

   bool GetClosedTrade(const int index, ClosedTradeInfo &trade)
   {
      if(index < 0 || index >= ArraySize(m_trades))
         return false;

      trade = m_trades[index];
      return true;
   }

   double GetBalance() { return m_balance; }
   double GetEquity() { return m_equity; }
   double GetFloatingProfit() { return m_floating_profit; }

   double GetDrawdownPercent()
   {
      return m_current_drawdown_percent;
   }

   double GetMaxDrawdownPercent()
   {
      return m_max_drawdown_percent;
   }

   double GetCustomCriterion()
   {
      UpdateCustomCriteria();
      return m_custom_criterion;
   }

   double GetComplexCriterion()
   {
      UpdateCustomCriteria();
      return m_complex_criterion;
   }

   double GetAverageTradesPerDay()
   {
      return CalculateAverageTradesPerDay();
   }

   double GetMaximumSingleLoss() { return m_max_single_loss; }

   double GetAverageHoldingDuration()
   {
      int count = ArraySize(m_trades);
      return count > 0
         ? SafeDivide(m_total_holding_seconds, (double)count)
         : 0.0;
   }

   string GetLastError() { return m_last_error; }

   bool GetResult(BacktestResult &result)
   {
      if(!m_initialized)
      {
         m_last_error = "Manager is not initialized";
         return false;
      }

      UpdateCustomCriteria();

      ZeroMemory(result);

      int total = ArraySize(m_trades);

      result.config_id = m_config.config_id;
      result.trader_type = m_config.trader_type;
      result.symbol = m_config.symbol;
      result.timeframe = m_config.timeframe;
      result.test_start = m_test_start;
      result.test_end = m_test_end;

      result.initial_balance = m_initial_balance;
      result.final_balance = m_balance;
      result.final_equity = m_equity;

      // Includes floating profit from an open position.
      result.total_profit = m_equity - m_initial_balance;

      result.total_trades = total;
      result.winning_trades = m_winning_trades;
      result.losing_trades = m_losing_trades;
      result.max_consecutive_losses = m_max_consecutive_losses;

      result.expected_payoff =
         total > 0
         ? SafeDivide(m_sum_trade_profit, (double)total)
         : 0.0;

      result.profit_factor = CalculateProfitFactor();
      result.recovery_factor = CalculateRecoveryFactor();
      result.sharpe_ratio = CalculateSharpeRatio();

      result.max_drawdown_money = m_max_drawdown_money;
      result.max_drawdown_percent = m_max_drawdown_percent;

      result.win_rate =
         total > 0
         ? SafeDivide((double)m_winning_trades * 100.0,
                      (double)total)
         : 0.0;

      result.custom_score = m_custom_criterion;
      result.complex_score = m_complex_criterion;
      result.ranking_score = m_complex_criterion;

      result.general_unqualified = false;
      result.contract_breached = false;
      result.qualification = AT_QUALIFICATION_UNCHECKED;
      result.failure_reason = "";

      return true;
   }
};

#endif // ADAPTIVE_TRADER_BACKTEST_POSITION_MANAGER_MQH
