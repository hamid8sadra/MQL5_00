
#property strict
#property indicator_chart_window
#property indicator_buffers 4
#property indicator_plots   2

//+------------------------------------------------------------------+
//| Fixed Period MA                                                  |
//+------------------------------------------------------------------+
#property indicator_label1  "Fixed Period MA"
#property indicator_type1   DRAW_COLOR_LINE
#property indicator_color1  clrDodgerBlue, clrLightSteelBlue
#property indicator_width1  2

//+------------------------------------------------------------------+
//| Adaptive Fixed Tick MA                                           |
//+------------------------------------------------------------------+
#property indicator_label2  "Adaptive Tick MA"
#property indicator_type2   DRAW_COLOR_LINE
#property indicator_color2  clrOrangeRed, clrSandyBrown
#property indicator_width2  2


//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+

input group "General"

input string          InpSymbol            = "";
input int             InpPeriod            = 15;
input ENUM_TIMEFRAMES InpTimeframe         = PERIOD_CURRENT;

input group "Adaptive Tick MA"

input int             InpVolumeMAPeriod    = 100;
input int             InpMovingAverageCount = 5;
input double          InpPeriodRatio       = 1.6;

input group "Display"

input bool            InpShowFixedPeriodMA = true;
input bool            InpShowFixedTickMA   = true;


//+------------------------------------------------------------------+
//| Buffers                                                          |
//+------------------------------------------------------------------+

double FixedPeriodBuffer[];
double FixedPeriodColorBuffer[];

double FixedTickBuffer[];
double FixedTickColorBuffer[];


//+------------------------------------------------------------------+
//| Class: CDualMovingAverage                                        |
//+------------------------------------------------------------------+
class CDualMovingAverage
{
private:

   string m_symbol;

   int m_period;
   int m_volume_ma_period;

   int m_ma_count;
   double m_period_ratio;

   ENUM_TIMEFRAMES m_timeframe;

   bool m_initialized;
   bool m_failed;

   // Fixed Period MA
   datetime m_last_m1_bar_time;
   double m_fixed_period_value;

   // Hourly volume estimation
   datetime m_last_h1_bar_time;

   double m_average_hourly_volume;
   double m_target_tick_period;

   // Multiple tick MAs
   int m_ma_periods[];
   double m_ma_sums[];
   double m_ma_values[];

   // Ring buffer
   double m_tick_prices[];

   int m_ring_capacity;
   int m_ring_write_index;
   int m_tick_count;

   // Tick tracking
   long m_last_tick_time_msc;
   double m_last_bid;
   double m_last_ask;
   double m_last_last;

   // Final tick MA
   double m_fixed_tick_value;

   // Minimum required chart candles
   double m_average_ticks_per_chart_bar;


private:

   //===============================================================
   // Average OHLC
   //===============================================================

   double CandlePrice(const MqlRates &rate)
   {
      return (rate.open +
              rate.high +
              rate.low +
              rate.close) / 4.0;
   }


   //===============================================================
   // Estimate average hourly tick volume
   //===============================================================

   bool CalculateHourlyVolumeAverage()
   {
      MqlRates rates[];

      ArraySetAsSeries(rates, true);

      int copied = CopyRates(
         m_symbol,
         PERIOD_H1,
         1,
         m_volume_ma_period,
         rates
      );

      if(copied != m_volume_ma_period)
         return false;

      double sum = 0;

      for(int i = 0; i < copied; i++)
         sum += (double)rates[i].tick_volume;

      m_average_hourly_volume =
         sum / (double)m_volume_ma_period;

      return (m_average_hourly_volume > 0);
   }


   //===============================================================
   // Calculate target tick period
   //===============================================================

   bool CalculateTargetTickPeriod()
   {
      if(m_average_hourly_volume <= 0)
         return false;

      // InpPeriod represents minutes.

      m_target_tick_period =
         m_average_hourly_volume *
         (double)m_period / 60.0;

      return (m_target_tick_period >= 1.0);
   }


   //===============================================================
   // Create fixed MA periods
   //===============================================================

   bool CreateMovingAveragePeriods()
   {
      if(m_ma_count < 3 || m_ma_count % 2 == 0)
      {
         Print("ERROR: Moving average count must be an odd number >= 3.");

         return false;
      }

      if(m_period_ratio <= 1.0)
      {
         Print("ERROR: Period ratio must be greater than 1.");

         return false;
      }

      ArrayResize(m_ma_periods, m_ma_count);
      ArrayResize(m_ma_sums, m_ma_count);
      ArrayResize(m_ma_values, m_ma_count);

      int middle = m_ma_count / 2;

      for(int i = 0; i < m_ma_count; i++)
      {
         int exponent = i - middle;

         double calculated_period =
            m_target_tick_period *
            MathPow(m_period_ratio, exponent);

         int period = (int)MathMax(
            1.0,
            MathRound(calculated_period)
         );

         m_ma_periods[i] = period;

         m_ma_sums[i] = 0;
         m_ma_values[i] = EMPTY_VALUE;

         if(i > 0 && m_ma_periods[i] <= m_ma_periods[i-1])
         {
            Print("ERROR: MA periods are not strictly increasing.");

            return false;
         }
      }

      m_ring_capacity = m_ma_periods[m_ma_count - 1];

      ArrayResize(
         m_tick_prices,
         m_ring_capacity
      );

      ArrayInitialize(m_tick_prices, 0);

      m_ring_write_index = 0;
      m_tick_count = 0;

      Print("Tick MA periods:");

      for(int i = 0; i < m_ma_count; i++)
      {
         Print(
            "MA ",
            i + 1,
            " Period = ",
            m_ma_periods[i]
         );
      }

      return true;
   }


   //===============================================================
   // Add a tick price to all SMA calculations
   //===============================================================

   void AddTickPrice(const double price)
   {
      if(m_ring_capacity <= 0)
         return;

      // Update each SMA using one outgoing and one incoming price.

      for(int i = 0; i < m_ma_count; i++)
      {
         int period = m_ma_periods[i];

         if(m_tick_count >= period)
         {
            int oldest_index =
               m_ring_write_index - period;

            if(oldest_index < 0)
               oldest_index += m_ring_capacity;

            m_ma_sums[i] -=
               m_tick_prices[oldest_index];
         }

         m_ma_sums[i] += price;

         if(m_tick_count + 1 >= period)
         {
            m_ma_values[i] =
               m_ma_sums[i] / (double)period;
         }
      }

      // Store incoming price.

      m_tick_prices[m_ring_write_index] = price;

      m_ring_write_index++;

      if(m_ring_write_index >= m_ring_capacity)
         m_ring_write_index = 0;

      if(m_tick_count < m_ring_capacity)
         m_tick_count++;
   }


   //===============================================================
   // Initialize historical tick data
   //===============================================================

   bool InitializeTickHistory()
   {
      double average_ticks_per_hour =
         m_average_hourly_volume;

      if(average_ticks_per_hour <= 0)
         return false;

      int maximum_period =
         m_ring_capacity;

      // Estimate required historical duration.
      // Add 50% extra to compensate for volume variation.

      double required_hours =
         (double)maximum_period /
         average_ticks_per_hour * 1.5;

      required_hours += 2.0;

      // Limit initial history request to 30 days.
      required_hours = MathMin(required_hours, 720.0);

      datetime end_time = TimeCurrent();

      datetime start_time =
         end_time - (int)(required_hours * 3600.0);

      MqlTick ticks[];

      int copied = CopyTicksRange(
         m_symbol,
         ticks,
         COPY_TICKS_ALL,
         (ulong)start_time * 1000,
         (ulong)end_time * 1000 + 999
      );

      if(copied <= 0)
      {
         Print("ERROR: Unable to load historical ticks.");

         return false;
      }

      int first_index = MathMax(
         0,
         copied - maximum_period
      );

      for(int i = first_index; i < copied; i++)
      {
         double price = EMPTY_VALUE;

         if(ticks[i].bid > 0 && ticks[i].ask > 0)
         {
            price =
               (ticks[i].bid + ticks[i].ask) / 2.0;
         }
         else if(ticks[i].last > 0)
         {
            price = ticks[i].last;
         }

         if(price == EMPTY_VALUE)
            continue;

         AddTickPrice(price);

         m_last_tick_time_msc =
            (long)ticks[i].time_msc;

         m_last_bid = ticks[i].bid;
         m_last_ask = ticks[i].ask;
         m_last_last = ticks[i].last;
      }

      Print(
         "Historical ticks loaded: ",
         m_tick_count,
         " / ",
         m_ring_capacity
      );

      return true;
   }


   //===============================================================
   // Update minimum chart candle requirement
   //===============================================================

   void UpdateAverageTicksPerChartBar()
   {
      int seconds = PeriodSeconds(m_timeframe);

      if(seconds <= 0)
      {
         m_average_ticks_per_chart_bar = 0;
         return;
      }

      m_average_ticks_per_chart_bar =
         m_average_hourly_volume *
         (double)seconds / 3600.0;
   }


   //===============================================================
   // Calculate final adaptive MA
   //===============================================================

   bool CalculateFinalTickMA()
   {
      if(m_target_tick_period < m_ma_periods[0] ||
         m_target_tick_period > m_ma_periods[m_ma_count - 1])
      {
         Print(
            "ERROR: Target tick period outside MA range. ",
            "Target = ",
            m_target_tick_period,
            ", Minimum = ",
            m_ma_periods[0],
            ", Maximum = ",
            m_ma_periods[m_ma_count - 1]
         );

         m_failed = true;

         return false;
      }

      // Find two neighboring MA periods.

      for(int i = 0; i < m_ma_count - 1; i++)
      {
         double p1 = (double)m_ma_periods[i];
         double p2 = (double)m_ma_periods[i + 1];

         if(m_target_tick_period >= p1 &&
            m_target_tick_period <= p2)
         {
            if(m_ma_values[i] == EMPTY_VALUE ||
               m_ma_values[i + 1] == EMPTY_VALUE)
               return false;

            // Logarithmic interpolation.

            double log_p1 = MathLog(p1);
            double log_p2 = MathLog(p2);
            double log_target =
               MathLog(m_target_tick_period);

            double weight1 =
               (log_p2 - log_target) /
               (log_p2 - log_p1);

            double weight2 = 1.0 - weight1;

            m_fixed_tick_value =
               weight1 * m_ma_values[i] +
               weight2 * m_ma_values[i + 1];

            return true;
         }
      }

      return false;
   }


public:

   //===============================================================
   // Constructor
   //===============================================================

   CDualMovingAverage()
   {
      m_symbol = "";

      m_period = 15;
      m_volume_ma_period = 100;

      m_ma_count = 5;
      m_period_ratio = 1.6;

      m_timeframe = PERIOD_CURRENT;

      m_initialized = false;
      m_failed = false;

      m_last_m1_bar_time = 0;
      m_fixed_period_value = EMPTY_VALUE;

      m_last_h1_bar_time = 0;

      m_average_hourly_volume = 0;
      m_target_tick_period = 0;

      m_ring_capacity = 0;
      m_ring_write_index = 0;
      m_tick_count = 0;

      m_last_tick_time_msc = 0;
      m_last_bid = 0;
      m_last_ask = 0;
      m_last_last = 0;

      m_fixed_tick_value = EMPTY_VALUE;

      m_average_ticks_per_chart_bar = 0;
   }


   //===============================================================
   // Initialize
   //===============================================================

   bool Initialize(
      string symbol,
      int period,
      ENUM_TIMEFRAMES timeframe,
      int volume_ma_period,
      int moving_average_count,
      double period_ratio
   )
   {
      m_symbol = symbol;

      m_period = period;
      m_timeframe = timeframe;

      m_volume_ma_period = volume_ma_period;

      m_ma_count = moving_average_count;
      m_period_ratio = period_ratio;

      if(m_period < 1 ||
         m_volume_ma_period < 1)
         return false;

      if(!SymbolSelect(m_symbol, true))
         return false;

      // Initialize M1 reference.

      m_last_m1_bar_time =
         iTime(m_symbol, PERIOD_M1, 0);

      // Initialize H1 reference.

      m_last_h1_bar_time =
         iTime(m_symbol, PERIOD_H1, 0);

      if(m_last_m1_bar_time <= 0 ||
         m_last_h1_bar_time <= 0)
         return false;

      // Initial volume estimate.

      if(!CalculateHourlyVolumeAverage())
      {
         Print("ERROR: Cannot calculate hourly volume SMA.");

         return false;
      }

      if(!CalculateTargetTickPeriod())
         return false;

      // Create fixed MA periods.

      if(!CreateMovingAveragePeriods())
         return false;

      UpdateAverageTicksPerChartBar();

      // Load initial tick history.

      if(!InitializeTickHistory())
         return false;

      CalculateFinalTickMA();

      m_initialized = true;

      return true;
   }


   //===============================================================
   // Update Fixed Period MA
   //===============================================================

   double UpdateFixedPeriodMA()
   {
      if(m_failed)
         return EMPTY_VALUE;

      datetime current_time =
         iTime(m_symbol, PERIOD_M1, 0);

      if(current_time <= 0)
         return EMPTY_VALUE;

      // Only recalculate on a new M1 candle.

      if(current_time == m_last_m1_bar_time)
         return m_fixed_period_value;

      m_last_m1_bar_time = current_time;

      MqlRates rates[];

      ArraySetAsSeries(rates, true);

      int copied = CopyRates(
         m_symbol,
         PERIOD_M1,
         1,
         m_period,
         rates
      );

      if(copied != m_period)
         return m_fixed_period_value;

      double sum = 0;

      for(int i = 0; i < copied; i++)
         sum += CandlePrice(rates[i]);

      m_fixed_period_value =
         sum / (double)m_period;

      return m_fixed_period_value;
   }


   //===============================================================
   // Update hourly volume SMA and target tick period
   //===============================================================

   bool CheckHourlyUpdate()
   {
      if(m_failed)
         return false;

      datetime current_time =
         iTime(m_symbol, PERIOD_H1, 0);

      if(current_time <= 0)
         return false;

      if(current_time == m_last_h1_bar_time)
         return true;

      m_last_h1_bar_time = current_time;

      if(!CalculateHourlyVolumeAverage())
      {
         Print("ERROR: Hourly volume SMA update failed.");

         m_failed = true;

         return false;
      }

      if(!CalculateTargetTickPeriod())
      {
         m_failed = true;

         return false;
      }

      UpdateAverageTicksPerChartBar();

      // Check whether the new target remains inside
      // the original MA period range.

      if(!CalculateFinalTickMA())
      {
         Print("ERROR: Adaptive MA stopped.");

         m_failed = true;

         return false;
      }

      Print(
         "Hourly update: Average hourly ticks = ",
         m_average_hourly_volume,
         ", Target tick period = ",
         m_target_tick_period
      );

      return true;
   }


   //===============================================================
   // Update Fixed Tick MA
   //===============================================================

   double UpdateFixedTickMA()
   {
      if(m_failed)
         return EMPTY_VALUE;

      MqlTick tick;

      if(!SymbolInfoTick(m_symbol, tick))
         return m_fixed_tick_value;

      // Avoid duplicate tick processing.

      if((long)tick.time_msc == m_last_tick_time_msc &&
         tick.bid == m_last_bid &&
         tick.ask == m_last_ask &&
         tick.last == m_last_last)
      {
         return m_fixed_tick_value;
      }

      double price = EMPTY_VALUE;

      if(tick.bid > 0 && tick.ask > 0)
      {
         price = (tick.bid + tick.ask) / 2.0;
      }
      else if(tick.last > 0)
      {
         price = tick.last;
      }

      if(price == EMPTY_VALUE)
         return m_fixed_tick_value;

      m_last_tick_time_msc = (long)tick.time_msc;

      m_last_bid = tick.bid;
      m_last_ask = tick.ask;
      m_last_last = tick.last;

      // Update all five SMA calculations.

      AddTickPrice(price);

      // Calculate adaptive result.

      if(!CalculateFinalTickMA())
         return EMPTY_VALUE;

      return m_fixed_tick_value;
   }


   //===============================================================
   // Minimum required chart candles
   //===============================================================

   int MinimumRequiredCandles()
   {
      if(m_average_ticks_per_chart_bar <= 0)
         return 0;

      return (int)MathCeil(
         m_target_tick_period /
         m_average_ticks_per_chart_bar
      );
   }


   //===============================================================
   // Getters
   //===============================================================

   double GetFixedPeriodValue()
   {
      return m_fixed_period_value;
   }

   double GetFixedTickValue()
   {
      return m_fixed_tick_value;
   }

   double GetTargetTickPeriod()
   {
      return m_target_tick_period;
   }

   double GetAverageHourlyVolume()
   {
      return m_average_hourly_volume;
   }

   int GetMinimumPeriod()
   {
      if(m_ma_count <= 0)
         return 0;

      return m_ma_periods[0];
   }

   int GetMaximumPeriod()
   {
      if(m_ma_count <= 0)
         return 0;

      return m_ma_periods[m_ma_count - 1];
   }

   int GetAvailableTickCount()
   {
      return m_tick_count;
   }

   bool IsFailed()
   {
      return m_failed;
   }


   //===============================================================
   // Release
   //===============================================================

   void Release()
   {
      ArrayFree(m_tick_prices);
      ArrayFree(m_ma_periods);
      ArrayFree(m_ma_sums);
      ArrayFree(m_ma_values);

      m_initialized = false;
   }
};


//+------------------------------------------------------------------+
//| Global instance                                                  |
//+------------------------------------------------------------------+

CDualMovingAverage MA;


//+------------------------------------------------------------------+
//| OnInit                                                           |
//+------------------------------------------------------------------+

int OnInit()
{
   string symbol = InpSymbol;

   if(symbol == "")
      symbol = _Symbol;

   ENUM_TIMEFRAMES timeframe = InpTimeframe;

   if(timeframe == PERIOD_CURRENT)
      timeframe = (ENUM_TIMEFRAMES)_Period;


   // Configure buffers.

   SetIndexBuffer(
      0,
      FixedPeriodBuffer,
      INDICATOR_DATA
   );

   SetIndexBuffer(
      1,
      FixedPeriodColorBuffer,
      INDICATOR_COLOR_INDEX
   );

   SetIndexBuffer(
      2,
      FixedTickBuffer,
      INDICATOR_DATA
   );

   SetIndexBuffer(
      3,
      FixedTickColorBuffer,
      INDICATOR_COLOR_INDEX
   );

   ArraySetAsSeries(FixedPeriodBuffer, true);
   ArraySetAsSeries(FixedPeriodColorBuffer, true);

   ArraySetAsSeries(FixedTickBuffer, true);
   ArraySetAsSeries(FixedTickColorBuffer, true);


   // Configure plots.

   PlotIndexSetInteger(0, PLOT_COLOR_INDEXES, 2);
   PlotIndexSetInteger(1, PLOT_COLOR_INDEXES, 2);

   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(1, PLOT_EMPTY_VALUE, EMPTY_VALUE);


   // Initialize class.

   if(!MA.Initialize(
      symbol,
      InpPeriod,
      timeframe,
      InpVolumeMAPeriod,
      InpMovingAverageCount,
      InpPeriodRatio
   ))
   {
      Print("ERROR: Dual MA initialization failed.");

      return INIT_FAILED;
   }


   IndicatorSetString(
      INDICATOR_SHORTNAME,
      "Dual MA (" + IntegerToString(InpPeriod) + ")"
   );

   return INIT_SUCCEEDED;
}


//+------------------------------------------------------------------+
//| OnCalculate                                                      |
//+------------------------------------------------------------------+

int OnCalculate(
   const int rates_total,
   const int prev_calculated,
   const datetime &time[],
   const double &open[],
   const double &high[],
   const double &low[],
   const double &close[],
   const long &tick_volume[],
   const long &volume[],
   const int &spread[]
)
{
   if(rates_total <= 0)
      return 0;

   if(MA.IsFailed())
      return 0;

   // Hourly volume update.

   if(!MA.CheckHourlyUpdate())
      return 0;

   // Update both averages.

   double fixed_period_value =
      MA.UpdateFixedPeriodMA();

   double fixed_tick_value =
      MA.UpdateFixedTickMA();

   if(MA.IsFailed())
      return 0;


   // Determine recent candle ranges.

   int fixed_period_recent_bars =
      MathMin(InpPeriod, rates_total);

   int fixed_tick_recent_bars =
      MathMin(
         MA.MinimumRequiredCandles(),
         rates_total
      );


   // Fixed Period MA.

   if(InpShowFixedPeriodMA &&
      fixed_period_value != EMPTY_VALUE)
   {
      FixedPeriodBuffer[0] = fixed_period_value;

      FixedPeriodColorBuffer[0] = 0;
   }
   else
   {
      FixedPeriodBuffer[0] = EMPTY_VALUE;
   }


   // Fixed Tick MA.

   if(InpShowFixedTickMA &&
      fixed_tick_value != EMPTY_VALUE)
   {
      FixedTickBuffer[0] = fixed_tick_value;

      FixedTickColorBuffer[0] = 0;
   }
   else
   {
      FixedTickBuffer[0] = EMPTY_VALUE;
   }


   // Color existing historical values.

   for(int i = 1; i < rates_total; i++)
   {
      if(FixedPeriodBuffer[i] != EMPTY_VALUE)
      {
         FixedPeriodColorBuffer[i] =
            (i < fixed_period_recent_bars) ? 0 : 1;
      }

      if(FixedTickBuffer[i] != EMPTY_VALUE)
      {
         FixedTickColorBuffer[i] =
            (i < fixed_tick_recent_bars) ? 0 : 1;
      }
   }

   return rates_total;
}


//+------------------------------------------------------------------+
//| OnDeinit                                                         |
//+------------------------------------------------------------------+

void OnDeinit(const int reason)
{
   MA.Release();
}
