
#ifndef ADAPTIVE_TRADER_COMMON_MQH
#define ADAPTIVE_TRADER_COMMON_MQH

// ============================================================
// AdaptiveTrader_Common.mqh
// Shared contracts and data structures for AdaptiveTrader.
// No trading operations or external dependencies.
// ============================================================


// ------------------------------------------------------------
// Enumerations
// ------------------------------------------------------------

// Supported trade direction for a Trader configuration.
enum ENUM_AT_TRADE_DIRECTION
{
   AT_DIRECTION_BUY  = 0,
   AT_DIRECTION_SELL = 1,
   AT_DIRECTION_BOTH = 2
};

// High-level action requested by a Trader.
enum ENUM_AT_SIGNAL_ACTION
{
   AT_SIGNAL_NONE   = 0,
   AT_SIGNAL_OPEN_BUY,
   AT_SIGNAL_OPEN_SELL,
   AT_SIGNAL_CLOSE
};

// Trader implementation selector.
// Add one value when a new Trader implementation is introduced.
enum ENUM_AT_TRADER_TYPE
{
   AT_TRADER_WEIGHTED_PRICE_PDF = 0
};

// Lifecycle of a Trader instance.
enum ENUM_AT_TRADER_STATUS
{
   AT_TRADER_ACTIVE = 0,
   AT_TRADER_RETIRED,
   AT_TRADER_STOPPED
};

// Evaluation metric used to rank backtest configurations.
enum ENUM_AT_EVALUATION_CRITERION
{
   AT_CRITERION_BALANCE_MAX = 0,
   AT_CRITERION_PROFIT_MAX,
   AT_CRITERION_EXPECTED_PAYOFF_MAX,
   AT_CRITERION_PROFIT_FACTOR_MAX,
   AT_CRITERION_RECOVERY_FACTOR_MAX,
   AT_CRITERION_SHARPE_RATIO_MAX,
   AT_CRITERION_DRAWDOWN_MIN,
   AT_CRITERION_CUSTOM_MAX,
   AT_CRITERION_COMPLEX_MAX
};

// Status of a configuration's qualification assessment.
enum ENUM_AT_QUALIFICATION_STATUS
{
   AT_QUALIFICATION_UNCHECKED = 0,
   AT_QUALIFICATION_PASSED,
   AT_QUALIFICATION_FAILED
};


// ------------------------------------------------------------
// CandleData
// One historical or live market-data record.
// ------------------------------------------------------------

struct CandleData
{
   string   symbol;
   datetime time;

   double   open;
   double   high;
   double   low;
   double   close;

   long     tick_volume;
   long     real_volume;
   int      spread;          // Spread in points when supplied by source.

   double   bid;
   double   ask;

   bool     has_bid_ask;
};


// ------------------------------------------------------------
// TraderSignal
// Output produced by a Trader.
// A signal never sends a broker order by itself.
// ------------------------------------------------------------

struct TraderSignal
{
   ulong                  trader_id;
   ulong                  config_id;

   ENUM_AT_SIGNAL_ACTION  action;

   datetime               signal_time;

   double                 requested_price;
   double                 stop_loss;
   double                 take_profit;
   double                 volume;

   string                 reason;
};


// ------------------------------------------------------------
// TraderConfig
// Independent configuration and identity for one candidate.
// The configuration is not the same as a Trader instance.
// ------------------------------------------------------------

struct TraderConfig
{
   ulong                  config_id;
   ENUM_AT_TRADER_TYPE    trader_type;
   ENUM_AT_TRADE_DIRECTION direction;

   string                 symbol;
   ENUM_TIMEFRAMES        timeframe;

   double                 initial_deposit;
   double                 allocated_budget;

   // Optional serialized strategy parameters.
   // Interpretation belongs to the selected Trader implementation.
   string                 parameters;

   bool                   enabled;
};


// ------------------------------------------------------------
// PositionInfo
// Internal representation of an open position.
// ticket is the broker position ticket when available.
// trader_id identifies the owning Trader instance.
// ------------------------------------------------------------

struct PositionInfo
{
   ulong                 ticket;
   ulong                 position_identifier;

   ulong                 trader_id;
   ulong                 config_id;
   ulong                 magic_number;

   string                symbol;
   string                comment;

   ENUM_AT_TRADE_DIRECTION direction;

   double                volume;
   double                open_price;
   double                current_price;

   double                stop_loss;
   double                take_profit;

   datetime              open_time;

   double                profit;
   double                swap;
   double                commission;

   bool                  is_open;
};


// ------------------------------------------------------------
// ClosedTradeInfo
// Record of a completed trade for reporting and statistics.
// ------------------------------------------------------------

struct ClosedTradeInfo
{
   ulong                 trade_id;
   ulong                 position_identifier;

   ulong                 trader_id;
   ulong                 config_id;

   string                symbol;
   ENUM_AT_TRADE_DIRECTION direction;

   double                volume;
   double                open_price;
   double                close_price;

   datetime              open_time;
   datetime              close_time;

   double                gross_profit;
   double                commission;
   double                swap;
   double                net_profit;

   string                close_reason;
};


// ------------------------------------------------------------
// BacktestResult
// Aggregate outcome of testing one configuration.
// Values are populated by CBacktestPositionManager / CBacktester.
// ------------------------------------------------------------

struct BacktestResult
{
   ulong                  config_id;
   ENUM_AT_TRADER_TYPE    trader_type;

   string                 symbol;
   ENUM_TIMEFRAMES        timeframe;

   datetime               test_start;
   datetime               test_end;

   double                 initial_balance;
   double                 final_balance;
   double                 final_equity;

   double                 total_profit;
   double                 expected_payoff;
   double                 profit_factor;
   double                 recovery_factor;
   double                 sharpe_ratio;

   double                 max_drawdown_money;
   double                 max_drawdown_percent;

   int                    total_trades;
   int                    winning_trades;
   int                    losing_trades;
   int                    max_consecutive_losses;

   double                 win_rate;

   double                 custom_score;
   double                 complex_score;
   double                 ranking_score;

   bool                   general_unqualified;
   bool                   contract_breached;

   ENUM_AT_QUALIFICATION_STATUS qualification;

   string                 failure_reason;
};


// ------------------------------------------------------------
// Position state supplied to a Trader.
// The Trader receives state; it does not discover positions
// by querying broker tickets or magic numbers itself.
// ------------------------------------------------------------

struct TraderPositionState
{
   bool                   has_open_position;

   ulong                  trader_id;
   ulong                  position_ticket;

   ENUM_AT_TRADE_DIRECTION direction;

   double                 volume;
   double                 open_price;
   double                 current_price;

   datetime               open_time;
};


// ------------------------------------------------------------
// Stable identity helpers
// ------------------------------------------------------------

// Builds a short comment containing the Trader instance ID.
// Keep comments short to fit broker/platform limitations.
// Example: AT:123456789
string AT_BuildTraderComment(const ulong trader_id)
{
   return "AT:" + StringFormat("%I64u", trader_id);
}

#endif // ADAPTIVE_TRADER_COMMON_MQH
