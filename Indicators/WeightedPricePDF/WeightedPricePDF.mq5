
//+------------------------------------------------------------------+
//|                                                WeightedPricePDF.mq5
//+------------------------------------------------------------------+
#property strict

#property indicator_chart_window
#property indicator_plots   4
#property indicator_buffers 4

//--- Plot 0: Q50
#property indicator_label1  "Q50"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrDodgerBlue
#property indicator_width1  2

//--- Plot 1: Q95
#property indicator_label2  "Q95"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrRed
#property indicator_width2  1

//--- Plot 2: Q05
#property indicator_label3  "Q05"
#property indicator_type3   DRAW_LINE
#property indicator_color3  clrLimeGreen
#property indicator_width3  1

//--- Plot 3: Mode
#property indicator_label4  "Mode"
#property indicator_type4   DRAW_LINE
#property indicator_color4  clrOrange
#property indicator_width4  2

//--- Inputs
input int    inp_period        = 60;
input int    upper_quantile    = 95;
input int    lower_quantile    = 5;
input bool   use_1M_candles    = true;

input bool   show_q50          = true;
input bool   show_q95          = true;
input bool   show_q05          = true;
input bool   show_mode         = true;

input int    histogram_bins    = 100;
input bool   debug_mode        = false;

//--- Indicator buffers
double Q50Buffer[];
double Q95Buffer[];
double Q05Buffer[];
double ModeBuffer[];

//--- State
datetime g_last_processed_bar = 0;


//+------------------------------------------------------------------+
//| Debug                                                            |
//+------------------------------------------------------------------+
void DebugPrint(string msg)
{
   if(debug_mode)
      Print("[WeightedPricePDF] ", msg);
}


//+------------------------------------------------------------------+
//| Highest high                                                     |
//+------------------------------------------------------------------+
double FindHighestPrice(MqlRates &rates[], int count)
{
   double result = rates[0].high;

   for(int i = 1; i < count; i++)
      if(rates[i].high > result)
         result = rates[i].high;

   return result;
}


//+------------------------------------------------------------------+
//| Lowest low                                                       |
//+------------------------------------------------------------------+
double FindLowestPrice(MqlRates &rates[], int count)
{
   double result = rates[0].low;

   for(int i = 1; i < count; i++)
      if(rates[i].low < result)
         result = rates[i].low;

   return result;
}


//+------------------------------------------------------------------+
//| Build weighted histogram                                         |
//+------------------------------------------------------------------+
bool BuildWeightedHistogram(
   MqlRates &rates[],
   int count,
   int bins,
   double &histogram[],
   double &hist_low,
   double &hist_high,
   double &bin_width
)
{
   if(count <= 0 || bins <= 0)
      return false;

   ArrayResize(histogram, bins);
   ArrayInitialize(histogram, 0.0);

   hist_low  = FindLowestPrice(rates, count);
   hist_high = FindHighestPrice(rates, count);

   double price_range = hist_high - hist_low;

   //--- All candles have the same price
   if(price_range <= 0.0)
   {
      double total_weight = 0.0;

      for(int i = 0; i < count; i++)
         total_weight += (double)rates[i].tick_volume;

      histogram[0] = total_weight;
      bin_width = 0.0;

      return true;
   }

   bin_width = price_range / bins;

   //--- Process candles
   for(int i = 0; i < count; i++)
   {
      double candle_low   = rates[i].low;
      double candle_high  = rates[i].high;
      double candle_weight = (double)rates[i].tick_volume;

      if(candle_weight <= 0.0)
         continue;

      double candle_range = candle_high - candle_low;

      //--- Zero-range candle
      if(candle_range <= 0.0)
      {
         int b = (int)MathFloor(
            (candle_low - hist_low) / bin_width
         );

         if(b < 0)
            b = 0;

         if(b >= bins)
            b = bins - 1;

         histogram[b] += candle_weight;

         continue;
      }

      int first_bin = (int)MathFloor(
         (candle_low - hist_low) / bin_width
      );

      int last_bin = (int)MathFloor(
         (candle_high - hist_low) / bin_width
      );

      if(first_bin < 0)
         first_bin = 0;

      if(last_bin >= bins)
         last_bin = bins - 1;

      //--- Distribute weight by geometric overlap
      for(int b = first_bin; b <= last_bin; b++)
      {
         double bin_low =
            hist_low + b * bin_width;

         double bin_high =
            bin_low + bin_width;

         double overlap_low =
            MathMax(candle_low, bin_low);

         double overlap_high =
            MathMin(candle_high, bin_high);

         double overlap =
            overlap_high - overlap_low;

         if(overlap > 0.0)
         {
            double fraction =
               overlap / candle_range;

            histogram[b] +=
               candle_weight * fraction;
         }
      }
   }

   return true;
}


//+------------------------------------------------------------------+
//| Histogram quantile                                               |
//+------------------------------------------------------------------+
double HistogramQuantile(
   double &histogram[],
   int bins,
   double hist_low,
   double bin_width,
   double quantile
)
{
   if(bins <= 0)
      return EMPTY_VALUE;

   double total_weight = 0.0;

   for(int i = 0; i < bins; i++)
      total_weight += histogram[i];

   if(total_weight <= 0.0)
      return EMPTY_VALUE;

   if(quantile <= 0.0)
      return hist_low;

   if(quantile >= 1.0)
      return hist_low + bins * bin_width;

   double target =
      total_weight * quantile;

   double cumulative = 0.0;

   for(int i = 0; i < bins; i++)
   {
      double w = histogram[i];

      if(w <= 0.0)
         continue;

      double next =
         cumulative + w;

      if(next >= target)
      {
         double fraction =
            (target - cumulative) / w;

         fraction =
            MathMax(0.0,
            MathMin(1.0, fraction));

         return hist_low +
                (i + fraction) * bin_width;
      }

      cumulative = next;
   }

   return hist_low + bins * bin_width;
}


//+------------------------------------------------------------------+
//| Histogram mode                                                   |
//+------------------------------------------------------------------+
double HistogramMode(
   double &histogram[],
   int bins,
   double hist_low,
   double bin_width
)
{
   if(bins <= 0)
      return EMPTY_VALUE;

   int best_bin = 0;
   double best_weight = histogram[0];

   for(int i = 1; i < bins; i++)
   {
      if(histogram[i] > best_weight)
      {
         best_weight = histogram[i];
         best_bin = i;
      }
   }

   return hist_low +
          (best_bin + 0.5) * bin_width;
}


//+------------------------------------------------------------------+
//| Load source candles                                              |
//+------------------------------------------------------------------+
bool LoadSourceCandles(
   MqlRates &rates[]
)
{
   ENUM_TIMEFRAMES source_tf =
      use_1M_candles
      ? PERIOD_M1
      : (ENUM_TIMEFRAMES)_Period;

   ArrayResize(rates, 0);

   // shift = 1:
   // only CLOSED candles
   int copied = CopyRates(
      _Symbol,
      source_tf,
      1,
      inp_period,
      rates
   );

   if(copied != inp_period)
   {
      DebugPrint(
         StringFormat(
            "CopyRates failed/insufficient: requested=%d copied=%d",
            inp_period,
            copied
         )
      );

      return false;
   }

   ArraySetAsSeries(rates, false);

   return true;
}


//+------------------------------------------------------------------+
//| Calculate distribution                                           |
//+------------------------------------------------------------------+
bool CalculateDistribution(
   double &q05,
   double &q50,
   double &q95,
   double &mode
)
{
   MqlRates rates[];

   if(!LoadSourceCandles(rates))
      return false;

   int count = ArraySize(rates);

   if(count != inp_period)
      return false;

   double histogram[];

   double hist_low;
   double hist_high;
   double bin_width;

   if(!BuildWeightedHistogram(
      rates,
      count,
      histogram_bins,
      histogram,
      hist_low,
      hist_high,
      bin_width
   ))
      return false;

   q05 = HistogramQuantile(
      histogram,
      histogram_bins,
      hist_low,
      bin_width,
      lower_quantile / 100.0
   );

   q50 = HistogramQuantile(
      histogram,
      histogram_bins,
      hist_low,
      bin_width,
      0.50
   );

   q95 = HistogramQuantile(
      histogram,
      histogram_bins,
      hist_low,
      bin_width,
      upper_quantile / 100.0
   );

   mode = HistogramMode(
      histogram,
      histogram_bins,
      hist_low,
      bin_width
   );

   if(debug_mode)
   {
      double total_hist = 0.0;
      double total_volume = 0.0;

      for(int i = 0; i < histogram_bins; i++)
         total_hist += histogram[i];

      for(int i = 0; i < count; i++)
         total_volume +=
            (double)rates[i].tick_volume;

      Print(
         StringFormat(
            "candles=%d volume=%.0f hist=%.0f | "
            "Q05=%.10f Q50=%.10f Q95=%.10f MODE=%.10f",
            count,
            total_volume,
            total_hist,
            q05,
            q50,
            q95,
            mode
         )
      );
   }

   return true;
}


//+------------------------------------------------------------------+
//| Process newly opened chart candle                                |
//+------------------------------------------------------------------+
void ProcessNewChartBar(
   datetime chart_bar_time
)
{
   double q05;
   double q50;
   double q95;
   double mode;

   if(!CalculateDistribution(
      q05,
      q50,
      q95,
      mode
   ))
      return;

   //--- Find buffer position of this chart candle
   int shift =
      iBarShift(
         _Symbol,
         _Period,
         chart_bar_time,
         false
      );

   if(shift < 0)
   {
      DebugPrint("Could not find chart bar.");
      return;
   }

   //--- Store the result on this candle
   Q05Buffer[shift]  = q05;
   Q50Buffer[shift]  = q50;
   Q95Buffer[shift]  = q95;
   ModeBuffer[shift] = mode;

   DebugPrint(
      StringFormat(
         "UPDATED chart bar %s shift=%d | "
         "Q05=%.10f Q50=%.10f Q95=%.10f MODE=%.10f",
         TimeToString(
            chart_bar_time,
            TIME_DATE | TIME_MINUTES
         ),
         shift,
         q05,
         q50,
         q95,
         mode
      )
   );
}


//+------------------------------------------------------------------+
//| Initialization                                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   SetIndexBuffer(
      0,
      Q50Buffer,
      INDICATOR_DATA
   );

   SetIndexBuffer(
      1,
      Q95Buffer,
      INDICATOR_DATA
   );

   SetIndexBuffer(
      2,
      Q05Buffer,
      INDICATOR_DATA
   );

   SetIndexBuffer(
      3,
      ModeBuffer,
      INDICATOR_DATA
   );

   ArraySetAsSeries(Q50Buffer, true);
   ArraySetAsSeries(Q95Buffer, true);
   ArraySetAsSeries(Q05Buffer, true);
   ArraySetAsSeries(ModeBuffer, true);

   //--- Plot 0
   PlotIndexSetInteger(
      0,
      PLOT_DRAW_TYPE,
      show_q50 ? DRAW_LINE : DRAW_NONE
   );

   PlotIndexSetInteger(
      0,
      PLOT_LINE_WIDTH,
      2
   );

   PlotIndexSetString(
      0,
      PLOT_LABEL,
      "Q50"
   );

   //--- Plot 1
   PlotIndexSetInteger(
      1,
      PLOT_DRAW_TYPE,
      show_q95 ? DRAW_LINE : DRAW_NONE
   );

   PlotIndexSetInteger(
      1,
      PLOT_LINE_WIDTH,
      1
   );

   PlotIndexSetString(
      1,
      PLOT_LABEL,
      "Q95"
   );

   //--- Plot 2
   PlotIndexSetInteger(
      2,
      PLOT_DRAW_TYPE,
      show_q05 ? DRAW_LINE : DRAW_NONE
   );

   PlotIndexSetInteger(
      2,
      PLOT_LINE_WIDTH,
      1
   );

   PlotIndexSetString(
      2,
      PLOT_LABEL,
      "Q05"
   );

   //--- Plot 3
   PlotIndexSetInteger(
      3,
      PLOT_DRAW_TYPE,
      show_mode ? DRAW_LINE : DRAW_NONE
   );

   PlotIndexSetInteger(
      3,
      PLOT_LINE_WIDTH,
      2
   );

   PlotIndexSetString(
      3,
      PLOT_LABEL,
      "Mode"
   );

   //--- Empty values
   for(int i = 0; i < 4; i++)
      PlotIndexSetDouble(
         i,
         PLOT_EMPTY_VALUE,
         EMPTY_VALUE
      );

   IndicatorSetString(
      INDICATOR_SHORTNAME,
      "Weighted Price Distribution"
   );

   g_last_processed_bar = 0;

   return INIT_SUCCEEDED;
}


//+------------------------------------------------------------------+
//| Main calculation                                                 |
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
   if(rates_total < 2)
      return 0;

   //==============================================================
   // First run
   //==============================================================
   if(prev_calculated == 0)
   {
      ArrayInitialize(
         Q50Buffer,
         EMPTY_VALUE
      );

      ArrayInitialize(
         Q95Buffer,
         EMPTY_VALUE
      );

      ArrayInitialize(
         Q05Buffer,
         EMPTY_VALUE
      );

      ArrayInitialize(
         ModeBuffer,
         EMPTY_VALUE
      );

      datetime current_bar =
         iTime(
            _Symbol,
            _Period,
            0
         );

      g_last_processed_bar =
         current_bar;

      // Initial calculation
      ProcessNewChartBar(current_bar);

      return rates_total;
   }

   //==============================================================
   // Detect new chart candle
   //==============================================================
   datetime current_bar =
      iTime(
         _Symbol,
         _Period,
         0
      );

   if(current_bar == 0)
      return rates_total;

   if(current_bar != g_last_processed_bar)
   {
      g_last_processed_bar =
         current_bar;

      ProcessNewChartBar(
         current_bar
      );

      // Make sure MT5 redraws the indicator
      ChartRedraw(0);
   }

   return rates_total;
}
//+------------------------------------------------------------------+

