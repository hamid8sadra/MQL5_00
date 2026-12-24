
#ifndef TRADER_WEIGHTED_PRICE_PDF_MQH
#define TRADER_WEIGHTED_PRICE_PDF_MQH

#include <AdaptiveTrader/AdaptiveTrader_Common.mqh>


// Produces signals only. Never sends broker orders.
class CWeightedPricePDF_Trader
{
private:
   TraderConfig m_config;

   ulong        m_trader_id;
   ulong        m_magic_number;

   bool         m_initialized;
   bool         m_retired;

   datetime     m_last_processed_time;
   int          m_indicator_handle;

   int          m_period;
   int          m_upper_quantile;
   int          m_lower_quantile;
   int          m_histogram_bins;
   bool         m_use_m1_candles;
   bool         m_debug_mode;

   ulong        m_buy_signals;
   ulong        m_sell_signals;
   ulong        m_close_signals;

   string       m_last_error;

   // ------------------------------------------------------------
   // Signal helpers
   // ------------------------------------------------------------

   TraderSignal MakeSignal(
      const ENUM_AT_SIGNAL_ACTION action,
      const datetime signal_time,
      const double requested_price,
      const string reason
   )
   {
      TraderSignal signal;

      signal.trader_id      = m_trader_id;
      signal.config_id      = m_config.config_id;
      signal.action         = action;
      signal.signal_time    = signal_time;
      signal.requested_price = requested_price;
      signal.stop_loss      = 0.0;
      signal.take_profit    = 0.0;
      signal.volume         = 0.0;
      signal.reason         = reason;

      return signal;
   }

   TraderSignal NoAction(
      const datetime signal_time,
      const string reason
   )
   {
      return MakeSignal(
         AT_SIGNAL_NONE,
         signal_time,
         0.0,
         reason
      );
   }

   bool IsValidIndicatorValue(const double value)
   {
      if(!MathIsValidNumber(value))
         return false;

      if(value == EMPTY_VALUE)
         return false;

      return value > 0.0;
   }

   // ------------------------------------------------------------
   // Configuration parsing
   //
   // Supported format:
   // period=60;upper_quantile=95;lower_quantile=5;
   // histogram_bins=100;use_1M_candles=true;debug_mode=false
   //
   // Unknown keys are ignored so other Trader types may use
   // their own configuration payload formats.
   // ------------------------------------------------------------

   string GetParameter(
      const string parameters,
      const string key,
      const string default_value
   )
   {
      string entries[];

      ushort separator = StringGetCharacter(";", 0);
      int count = StringSplit(parameters, separator, entries);

      string prefix = key + "=";

      for(int i = 0; i < count; ++i)
      {
         string entry = entries[i];
         StringTrimLeft(entry);
         StringTrimRight(entry);

         if(StringFind(entry, prefix) != 0)
            continue;

         string value = StringSubstr(entry, StringLen(prefix));
         StringTrimLeft(value);
         StringTrimRight(value);

         return value;
      }

      return default_value;
   }

   bool ParseBoolean(
      const string value,
      const bool default_value
   )
   {
      string normalized = value;
      StringToLower(normalized);

      if(normalized == "true" || normalized == "1")
         return true;

      if(normalized == "false" || normalized == "0")
         return false;

      return default_value;
   }

   bool LoadParameters()
   {
      string parameters = m_config.parameters;

      m_period = (int)StringToInteger(
         GetParameter(parameters, "period", "60")
      );

      m_upper_quantile = (int)StringToInteger(
         GetParameter(parameters, "upper_quantile", "95")
      );

      m_lower_quantile = (int)StringToInteger(
         GetParameter(parameters, "lower_quantile", "5")
      );

      m_histogram_bins = (int)StringToInteger(
         GetParameter(parameters, "histogram_bins", "100")
      );

      m_use_m1_candles = ParseBoolean(
         GetParameter(parameters, "use_1M_candles", "true"),
         true
      );

      m_debug_mode = ParseBoolean(
         GetParameter(parameters, "debug_mode", "false"),
         false
      );

      if(m_period < 2)
      {
         m_last_error = "period must be at least 2";
         return false;
      }

      if(m_lower_quantile < 0 ||
         m_lower_quantile >= 50)
      {
         m_last_error = "lower_quantile must be in [0, 49]";
         return false;
      }

      if(m_upper_quantile <= 50 ||
         m_upper_quantile > 100)
      {
         m_last_error = "upper_quantile must be in [51, 100]";
         return false;
      }

      if(m_histogram_bins < 2)
      {
         m_last_error = "histogram_bins must be at least 2";
         return false;
      }

      return true;
   }

   // ------------------------------------------------------------
   // Indicator setup
   //
   // Buffer indexes in WeightedPricePDF.mq5:
   // 0 = Q50, 1 = Q95, 2 = Q05, 3 = Mode
   // ------------------------------------------------------------

   bool CreateIndicator()
   {
      string symbol = m_config.symbol;

      if(symbol == "")
         symbol = _Symbol;

      ENUM_TIMEFRAMES timeframe = m_config.timeframe;

      if(timeframe == PERIOD_CURRENT)
         timeframe = (ENUM_TIMEFRAMES)_Period;

      ResetLastError();

      m_indicator_handle = iCustom(
         symbol,
         timeframe,
         "AdaptiveTrader\\WeightedPricePDF",
         m_period,
         m_upper_quantile,
         m_lower_quantile,
         m_use_m1_candles,
         true,   // show_q50
         true,   // show_q95
         true,   // show_q05
         true,   // show_mode
         m_histogram_bins,
         m_debug_mode
      );

      if(m_indicator_handle == INVALID_HANDLE)
      {
         m_last_error = StringFormat(
            "iCustom failed. Error=%d",
            GetLastError()
         );

         return false;
      }

      return true;
   }

   bool ReadIndicatorValues(
      double &q50,
      double &q95,
      double &q05,
      double &mode
   )
   {
      if(m_indicator_handle == INVALID_HANDLE)
         return false;

      // The indicator calculates its distribution from CLOSED
      // source candles, then writes the result to the current
      // chart-bar buffer slot. Therefore buffer shift 0 is
      // intentional here; candle OHLC still comes from shift 1
      // in the caller that constructs CandleData.

      double values[1];

      if(CopyBuffer(m_indicator_handle, 0, 0, 1, values) != 1)
         return false;
      q50 = values[0];

      if(CopyBuffer(m_indicator_handle, 1, 0, 1, values) != 1)
         return false;
      q95 = values[0];

      if(CopyBuffer(m_indicator_handle, 2, 0, 1, values) != 1)
         return false;
      q05 = values[0];

      if(CopyBuffer(m_indicator_handle, 3, 0, 1, values) != 1)
         return false;
      mode = values[0];

      if(!IsValidIndicatorValue(q50) ||
         !IsValidIndicatorValue(q95) ||
         !IsValidIndicatorValue(q05) ||
         !IsValidIndicatorValue(mode))
      {
         return false;
      }

      return true;
   }

   bool DirectionAllowsBuy() const
   {
      return
         m_config.direction == AT_DIRECTION_BUY ||
         m_config.direction == AT_DIRECTION_BOTH;
   }

   bool DirectionAllowsSell() const
   {
      return
         m_config.direction == AT_DIRECTION_SELL ||
         m_config.direction == AT_DIRECTION_BOTH;
   }

public:
   // ------------------------------------------------------------
   // Constructor
   // ------------------------------------------------------------

   CWeightedPricePDF_Trader()
   {
      m_trader_id           = 0;
      m_magic_number        = 0;
      m_initialized         = false;
      m_retired             = false;
      m_last_processed_time = 0;
      m_indicator_handle    = INVALID_HANDLE;

      m_period              = 60;
      m_upper_quantile      = 95;
      m_lower_quantile      = 5;
      m_histogram_bins      = 100;
      m_use_m1_candles      = true;
      m_debug_mode          = false;

      m_buy_signals         = 0;
      m_sell_signals        = 0;
      m_close_signals       = 0;

      m_last_error          = "";
   }

   // ------------------------------------------------------------
   // Initialize one independent Trader instance.
   // trader_id must be unique for the lifetime of the EA's
   // identity namespace. magic_number is assigned by the owner.
   // ------------------------------------------------------------

   bool Init(
      const TraderConfig &config,
      const ulong trader_id,
      const ulong magic_number
   )
   {
      Shutdown();

      m_config       = config;
      m_trader_id    = trader_id;
      m_magic_number = magic_number;
      m_retired      = false;
      m_last_error   = "";

      if(trader_id == 0)
      {
         m_last_error = "trader_id must not be zero";
         return false;
      }

      if(magic_number == 0)
      {
         m_last_error = "magic_number must not be zero";
         return false;
      }

      if(!config.enabled)
      {
         m_last_error = "Configuration is disabled";
         return false;
      }

      if(config.trader_type != AT_TRADER_WEIGHTED_PRICE_PDF)
      {
         m_last_error = "Unsupported Trader type";
         return false;
      }

      if(!LoadParameters())
         return false;

      if(!CreateIndicator())
         return false;

      m_last_processed_time = 0;
      m_buy_signals         = 0;
      m_sell_signals        = 0;
      m_close_signals       = 0;

      m_initialized = true;

      if(m_debug_mode)
      {
         Print(
            "WeightedPricePDF Trader initialized. trader_id=",
            m_trader_id,
            " config_id=",
            m_config.config_id,
            " symbol=",
            m_config.symbol
         );
      }

      return true;
   }

   // ------------------------------------------------------------
   // Release the indicator handle.
   // Does not close broker positions.
   // ------------------------------------------------------------

   void Shutdown()
   {
      if(m_indicator_handle != INVALID_HANDLE)
      {
         IndicatorRelease(m_indicator_handle);
         m_indicator_handle = INVALID_HANDLE;
      }

      m_initialized = false;
   }

   // ------------------------------------------------------------
   // Retire this instance.
   // Retired Traders may close their own existing position,
   // but must never produce a new entry signal.
   // ------------------------------------------------------------

   void Retire()
   {
      m_retired = true;
   }

   bool IsRetired() const
   {
      return m_retired;
   }

   bool IsInitialized() const
   {
      return m_initialized;
   }

   ulong GetTraderId() const
   {
      return m_trader_id;
   }

   ulong GetConfigId() const
   {
      return m_config.config_id;
   }

   ulong GetMagicNumber() const
   {
      return m_magic_number;
   }

   string GetLastError() const
   {
      return m_last_error;
   }

   // ------------------------------------------------------------
   // Main public interface.
   //
   // candle must represent the latest CLOSED candle.
   // position must describe this Trader's own position only.
   //
   // The position manager remains responsible for validating
   // ownership and executing the returned signal.
   // ------------------------------------------------------------

   TraderSignal GetSignal(
      const CandleData &candle,
      const TraderPositionState &position
   )
   {
      if(!m_initialized)
         return NoAction(candle.time, "Trader is not initialized");

      if(candle.time <= 0)
         return NoAction(0, "Invalid candle time");

      if(candle.symbol != "" &&
         m_config.symbol != "" &&
         candle.symbol != m_config.symbol)
      {
         return NoAction(
            candle.time,
            "Candle symbol does not match Trader configuration"
         );
      }

      // Exactly one evaluation per candle.
      if(candle.time <= m_last_processed_time)
      {
         return NoAction(
            candle.time,
            "Candle already processed or out of order"
         );
      }

      m_last_processed_time = candle.time;

      if(!MathIsValidNumber(candle.close) ||
         candle.close <= 0.0)
      {
         return NoAction(candle.time, "Invalid candle close");
      }

      // Never use another Trader's position state to make
      // a decision for this instance.
      if(position.has_open_position &&
         position.trader_id != m_trader_id)
      {
         return NoAction(
            candle.time,
            "Position ownership mismatch"
         );
      }

      double q50 = 0.0;
      double q95 = 0.0;
      double q05 = 0.0;
      double mode = 0.0;

      if(!ReadIndicatorValues(q50, q95, q05, mode))
      {
         m_last_error = StringFormat(
            "Indicator data unavailable. Error=%d",
            GetLastError()
         );

         return NoAction(
            candle.time,
            "WeightedPricePDF buffers are not ready"
         );
      }

      // Existing position handling takes priority over entries.
      // A retired Trader can still request closure of its own
      // position.
      if(position.has_open_position)
      {
         if(position.direction == AT_DIRECTION_BUY &&
            candle.close >= q50)
         {
            ++m_close_signals;

            return MakeSignal(
               AT_SIGNAL_CLOSE,
               candle.time,
               candle.close,
               "Close BUY: candle close reached or exceeded Q50"
            );
         }

         if(position.direction == AT_DIRECTION_SELL &&
            candle.close <= q50)
         {
            ++m_close_signals;

            return MakeSignal(
               AT_SIGNAL_CLOSE,
               candle.time,
               candle.close,
               "Close SELL: candle close reached or fell below Q50"
            );
         }

         return NoAction(
            candle.time,
            "Position remains open; no exit condition"
         );
      }

      // No entry is permitted after retirement.
      if(m_retired)
      {
         return NoAction(
            candle.time,
            "Retired Trader cannot open new positions"
         );
      }

      if(!m_config.enabled)
         return NoAction(candle.time, "Configuration disabled");

      // Entry rules are evaluated on the CLOSED candle's close.
      // The PositionManager chooses the actual execution price.
      if(DirectionAllowsBuy() && candle.close <= q05)
      {
         ++m_buy_signals;

         return MakeSignal(
            AT_SIGNAL_OPEN_BUY,
            candle.time,
            candle.close,
            "Open BUY: candle close reached or fell below Q05"
         );
      }

      if(DirectionAllowsSell() && candle.close >= q95)
      {
         ++m_sell_signals;

         return MakeSignal(
            AT_SIGNAL_OPEN_SELL,
            candle.time,
            candle.close,
            "Open SELL: candle close reached or exceeded Q95"
         );
      }

      return NoAction(
         candle.time,
         "No entry or exit condition"
      );
   }

   // ------------------------------------------------------------
   // Minimal operational report.
   // This reports signal-generation activity, not trading P/L.
   // Financial performance belongs to the PositionManager
   // and BacktestPositionManager.
   // ------------------------------------------------------------

   string Report() const
   {
      return StringFormat(
         "TraderReport{trader_id=%I64u,config_id=%I64u,"
         "magic=%I64u,retired=%s,buy_signals=%I64u,"
         "sell_signals=%I64u,close_signals=%I64u,"
         "initialized=%s}",
         m_trader_id,
         m_config.config_id,
         m_magic_number,
         m_retired ? "true" : "false",
         m_buy_signals,
         m_sell_signals,
         m_close_signals,
         m_initialized ? "true" : "false"
      );
   }
};

#endif // TRADER_WEIGHTED_PRICE_PDF_MQH
