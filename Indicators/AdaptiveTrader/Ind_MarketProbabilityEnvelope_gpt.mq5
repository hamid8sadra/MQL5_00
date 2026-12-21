//+------------------------------------------------------------------+
//|                 Ind_MarketProbabilityEnvelope.mq5                |
//|                  Market Probability Envelope                     |
//|                                                                  |
//| M1-only, tick-volume-weighted empirical return distribution.     |
//| The envelope for each chart bar is built only from older M1      |
//| returns; the most recent completed M1 return is evaluated        |
//| against that envelope (no look-ahead / no self-inclusion).       |
//+------------------------------------------------------------------+
#property copyright "Market Probability Envelope"
#property version   "1.00"
#property strict

#property indicator_chart_window
#property indicator_buffers 7
#property indicator_plots   4

// Each DRAW_COLOR_LINE plot requires its data buffer followed by
// its color-index buffer. Keep the buffer order exactly as declared.
#property indicator_type1   DRAW_COLOR_LINE
#property indicator_label1  "Upper Envelope"
#property indicator_color1  clrDeepSkyBlue, clrTomato
#property indicator_style1  STYLE_SOLID
#property indicator_width1  1

#property indicator_type2   DRAW_COLOR_LINE
#property indicator_label2  "Median"
#property indicator_color2  clrSilver, clrTomato
#property indicator_style2  STYLE_SOLID
#property indicator_width2  1

#property indicator_type3   DRAW_COLOR_LINE
#property indicator_label3  "Lower Envelope"
#property indicator_color3  clrDeepSkyBlue, clrTomato
#property indicator_style3  STYLE_SOLID
#property indicator_width3  1

// Hidden fourth plot: exposed through CopyBuffer, not drawn on chart.
#property indicator_type4   DRAW_NONE
#property indicator_label4  "Z-Score"

//--- User inputs
input double InpBaseVolume       = 5000.0; // Base cumulative M1 tick volume
input int    InpVolumeStep       = 0;      // Target = BaseVolume * 1.6^Step
input double InpTailProbability  = 2.5;    // Lower/upper tail probability (%)

//--- Fixed implementation limits (not user-facing settings)
#define MAX_M1_BARS       200000
#define MAX_CHART_BARS    10000
#define MAX_SAMPLE_RETURNS 5000
#define COLOR_INSIDE      0
#define COLOR_OUTSIDE     1
#define MIN_STDDEV        1.0e-12

//--- Indicator buffers, in plot-required order
double UpperBuffer[];
double UpperColorBuffer[];
double MedianBuffer[];
double MedianColorBuffer[];
double LowerBuffer[];
double LowerColorBuffer[];
double ZScoreBuffer[];

//--- M1 history cache, chronological order (oldest -> newest)
MqlRates g_m1[];
datetime g_cachedLastM1Time = 0;
bool     g_cacheValid       = false;
double   g_targetVolume     = 0.0;

//--- Reusable scratch arrays. They grow when needed and are reused.
double g_sampleReturns[];
double g_sampleWeights[];
int    g_sampleCapacity = 0;

//+------------------------------------------------------------------+
//| Utility: midpoint of an M1 candle                                |
//+------------------------------------------------------------------+
double MidPrice(const MqlRates &bar)
{
   return 0.5 * (bar.high + bar.low);
}

//+------------------------------------------------------------------+
//| Clear one indicator point                                        |
//+------------------------------------------------------------------+
void ClearPoint(const int index)
{
   UpperBuffer[index]      = EMPTY_VALUE;
   MedianBuffer[index]     = EMPTY_VALUE;
   LowerBuffer[index]      = EMPTY_VALUE;
   ZScoreBuffer[index]     = EMPTY_VALUE;

   UpperColorBuffer[index] = COLOR_INSIDE;
   MedianColorBuffer[index]= COLOR_INSIDE;
   LowerColorBuffer[index] = COLOR_INSIDE;
}

//+------------------------------------------------------------------+
//| Clear a range of chart points                                    |
//+------------------------------------------------------------------+
void ClearRange(const int first, const int last)
{
   for(int i = first; i <= last; ++i)
      ClearPoint(i);
}

//+------------------------------------------------------------------+
//| Validate inputs and calculate target volume                     |
//+------------------------------------------------------------------+
bool InitializeTargetVolume()
{
   if(!MathIsValidNumber(InpBaseVolume) ||
      !MathIsValidNumber(InpTailProbability))
      return false;

   if(InpBaseVolume <= 0.0)
      return false;

   if(InpVolumeStep < -20 || InpVolumeStep > 100)
      return false;

   if(InpTailProbability <= 0.0 || InpTailProbability >= 50.0)
      return false;

   g_targetVolume = InpBaseVolume * MathPow(1.6, (double)InpVolumeStep);

   if(!MathIsValidNumber(g_targetVolume) ||
      g_targetVolume <= 0.0 ||
      g_targetVolume > 1.0e15)
      return false;

   return true;
}

//+------------------------------------------------------------------+
//| Load or incrementally update the M1 cache                        |
//+------------------------------------------------------------------+
bool RefreshM1Cache(const bool forceReload)
{
   if(forceReload || !g_cacheValid || ArraySize(g_m1) == 0)
   {
      MqlRates initial[];
      ArraySetAsSeries(initial, false);

      ResetLastError();
      int copied = CopyRates(_Symbol, PERIOD_M1, 0, MAX_M1_BARS, initial);
      if(copied < 2)
         return false;

      ArraySetAsSeries(initial, false);

      int keep = copied;
      if(keep > MAX_M1_BARS)
         keep = MAX_M1_BARS;

      ArrayResize(g_m1, keep);
      for(int i = 0; i < keep; ++i)
         g_m1[i] = initial[i];

      g_cachedLastM1Time = g_m1[keep - 1].time;
      g_cacheValid = true;
      return true;
   }

   // Check whether a new M1 bar has appeared. The current cached last
   // bar is included in the update range so its final tick volume is
   // refreshed when that bar closes.
   MqlRates latest[];
   ArraySetAsSeries(latest, false);

   int latestCount = CopyRates(_Symbol, PERIOD_M1, 0, 2, latest);
   if(latestCount < 1)
      return false;

   ArraySetAsSeries(latest, false);
   datetime newestTime = latest[latestCount - 1].time;

   if(newestTime <= g_cachedLastM1Time)
      return true;

   MqlRates delta[];
   ArraySetAsSeries(delta, false);

   datetime fromTime = g_cachedLastM1Time;
   datetime toTime   = newestTime;

   ResetLastError();
   int deltaCount = CopyRates(_Symbol, PERIOD_M1, fromTime, toTime, delta);
   if(deltaCount < 1)
      return false;

   ArraySetAsSeries(delta, false);

   int oldSize = ArraySize(g_m1);

   // The date-range copy includes its starting bar. Refresh that
   // cached bar (its volume may have changed while it was forming),
   // then append only genuinely newer bars.
   int firstNew = 0;
   if(delta[0].time == g_cachedLastM1Time)
   {
      g_m1[oldSize - 1] = delta[0];
      firstNew = 1;
   }

   int appendCount = deltaCount - firstNew;
   if(appendCount <= 0)
      return true;

   int newSize = oldSize + appendCount;

   // Keep the cache bounded. Retain the newest MAX_M1_BARS records.
   if(newSize > MAX_M1_BARS)
   {
      int removeCount = newSize - MAX_M1_BARS;
      int retainedOld = oldSize - removeCount;
      if(retainedOld < 0)
         retainedOld = 0;

      MqlRates merged[];
      if(ArrayResize(merged, retainedOld + appendCount) != retainedOld + appendCount)
         return false;

      for(int i = 0; i < retainedOld; ++i)
         merged[i] = g_m1[i + removeCount];

      for(int j = 0; j < appendCount; ++j)
         merged[retainedOld + j] = delta[firstNew + j];

      if(ArrayResize(g_m1, ArraySize(merged)) != ArraySize(merged))
         return false;

      for(int k = 0; k < ArraySize(merged); ++k)
         g_m1[k] = merged[k];
   }
   else
   {
      if(ArrayResize(g_m1, newSize) != newSize)
         return false;

      for(int j = 0; j < appendCount; ++j)
         g_m1[oldSize + j] = delta[firstNew + j];
   }

   int finalSize = ArraySize(g_m1);
   if(finalSize < 2)
      return false;

   g_cachedLastM1Time = g_m1[finalSize - 1].time;
   return true;
}

//+------------------------------------------------------------------+
//| Find the newest M1 bar whose open time is strictly before time   |
//| Binary search; cache is chronological.                          |
//+------------------------------------------------------------------+
int FindLastM1Before(const datetime refTime)
{
   int count = ArraySize(g_m1);
   if(count < 2)
      return -1;

   int low = 0;
   int high = count;

   while(low < high)
   {
      int mid = low + (high - low) / 2;
      if(g_m1[mid].time < refTime)
         low = mid + 1;
      else
         high = mid;
   }

   int result = low - 1;
   if(result < 1)
      return -1;

   return result;
}

//+------------------------------------------------------------------+
//| Sort returns ascending while keeping their weights aligned      |
//+------------------------------------------------------------------+
void QuickSortWeighted(double &values[],
                       double &weights[],
                       const int left,
                       const int right)
{
   int i = left;
   int j = right;
   double pivot = values[left + (right - left) / 2];

   while(i <= j)
   {
      while(values[i] < pivot)
         ++i;

      while(values[j] > pivot)
         --j;

      if(i <= j)
      {
         double valueTemp = values[i];
         values[i] = values[j];
         values[j] = valueTemp;

         double weightTemp = weights[i];
         weights[i] = weights[j];
         weights[j] = weightTemp;

         ++i;
         --j;
      }
   }

   if(left < j)
      QuickSortWeighted(values, weights, left, j);

   if(i < right)
      QuickSortWeighted(values, weights, i, right);
}

//+------------------------------------------------------------------+
//| Weighted empirical quantile                                      |
//| Arrays must already be sorted in ascending return order.         |
//+------------------------------------------------------------------+
double WeightedQuantile(const int count,
                        const double totalWeight,
                        const double probability)
{
   double threshold = probability * totalWeight;
   double cumulative = 0.0;

   for(int i = 0; i < count; ++i)
   {
      cumulative += g_sampleWeights[i];
      if(cumulative >= threshold)
         return g_sampleReturns[i];
   }

   return g_sampleReturns[count - 1];
}

//+------------------------------------------------------------------+
//| Build a prior-only sample and calculate its weighted statistics  |
//| The observed return at index k is deliberately excluded.         |
//+------------------------------------------------------------------+
bool BuildDistribution(const int k,
                       int &sampleCount,
                       double &totalWeight,
                       double &weightedMean,
                       double &weightedStdDev,
                       double &qLower,
                       double &qMedian,
                       double &qUpper)
{
   sampleCount  = 0;
   totalWeight  = 0.0;
   weightedMean = 0.0;
   weightedStdDev = 0.0;

   int count = ArraySize(g_m1);

   // Training starts at k-1, not k: return k is the observation
   // being evaluated and must not be part of its own distribution.
   for(int j = k - 1; j >= 1; --j)
   {
      // Do not treat missing minutes/weekend gaps as one-minute returns.
      if((g_m1[j].time - g_m1[j - 1].time) != 60)
         continue;

      double weight = (double)g_m1[j].tick_volume;
      if(weight <= 0.0)
         continue;

      double olderMid = MidPrice(g_m1[j - 1]);
      double newerMid = MidPrice(g_m1[j]);

      if(olderMid <= 0.0 || newerMid <= 0.0)
         continue;

      double value = MathLog(newerMid / olderMid);
      if(!MathIsValidNumber(value))
         continue;

      // Hard bound on per-point work. If the requested volume cannot
      // be reached within this many valid returns, leave this point empty.
      if(sampleCount >= MAX_SAMPLE_RETURNS)
         break;

      if(sampleCount >= g_sampleCapacity)
      {
         int newCapacity = g_sampleCapacity;
         if(newCapacity < 64)
            newCapacity = 64;
         else
            newCapacity *= 2;

         if(newCapacity > count)
            newCapacity = count;

         if(newCapacity <= g_sampleCapacity)
            break;

         if(ArrayResize(g_sampleReturns, newCapacity) != newCapacity)
            return false;
         if(ArrayResize(g_sampleWeights, newCapacity) != newCapacity)
            return false;

         g_sampleCapacity = newCapacity;
      }

      g_sampleReturns[sampleCount] = value;
      g_sampleWeights[sampleCount] = weight;
      ++sampleCount;

      totalWeight += weight;
      if(totalWeight >= g_targetVolume)
         break;
   }

   if(sampleCount < 2 || totalWeight < g_targetVolume)
      return false;

   // Weighted population moments.
   double sum = 0.0;
   for(int i = 0; i < sampleCount; ++i)
      sum += g_sampleReturns[i] * g_sampleWeights[i];

   weightedMean = sum / totalWeight;

   double varianceSum = 0.0;
   for(int i = 0; i < sampleCount; ++i)
   {
      double diff = g_sampleReturns[i] - weightedMean;
      varianceSum += g_sampleWeights[i] * diff * diff;
   }

   double variance = varianceSum / totalWeight;
   if(variance < 0.0)
      variance = 0.0;

   weightedStdDev = MathSqrt(variance);

   // Sorting is needed only for the three empirical quantiles.
   QuickSortWeighted(g_sampleReturns, g_sampleWeights, 0, sampleCount - 1);

   double tail = InpTailProbability / 100.0;
   qLower  = WeightedQuantile(sampleCount, totalWeight, tail);
   qMedian = WeightedQuantile(sampleCount, totalWeight, 0.5);
   qUpper  = WeightedQuantile(sampleCount, totalWeight, 1.0 - tail);

   return true;
}

//+------------------------------------------------------------------+
//| Calculate one chart point                                        |
//+------------------------------------------------------------------+
void CalculatePoint(const int chartIndex, const datetime refTime)
{
   ClearPoint(chartIndex);

   int k = FindLastM1Before(refTime);
   if(k < 2)
      return;

   // The observed M1 candle and its predecessor must be consecutive.
   if((g_m1[k].time - g_m1[k - 1].time) != 60)
      return;

   double previousMid = MidPrice(g_m1[k - 1]);
   double observedMid = MidPrice(g_m1[k]);

   if(previousMid <= 0.0 || observedMid <= 0.0)
      return;

   double observedReturn = MathLog(observedMid / previousMid);
   if(!MathIsValidNumber(observedReturn))
      return;

   int sampleCount = 0;
   double totalWeight = 0.0;
   double mean = 0.0;
   double stdDev = 0.0;
   double qLower = 0.0;
   double qMedian = 0.0;
   double qUpper = 0.0;

   if(!BuildDistribution(k,
                        sampleCount,
                        totalWeight,
                        mean,
                        stdDev,
                        qLower,
                        qMedian,
                        qUpper))
      return;

   double lower  = previousMid * MathExp(qLower);
   double median = previousMid * MathExp(qMedian);
   double upper  = previousMid * MathExp(qUpper);

   if(!MathIsValidNumber(lower) ||
      !MathIsValidNumber(median) ||
      !MathIsValidNumber(upper) ||
      lower <= 0.0 || median <= 0.0 || upper <= 0.0)
      return;

   UpperBuffer[chartIndex]  = upper;
   MedianBuffer[chartIndex] = median;
   LowerBuffer[chartIndex]  = lower;

   // The latest completed M1 candle is tested against a band built
   // exclusively from returns that occurred before that candle.
   int colorIndex = (observedMid >= lower && observedMid <= upper)
                    ? COLOR_INSIDE
                    : COLOR_OUTSIDE;

   UpperColorBuffer[chartIndex]  = colorIndex;
   MedianColorBuffer[chartIndex] = colorIndex;
   LowerColorBuffer[chartIndex]  = colorIndex;

   if(stdDev > MIN_STDDEV)
   {
      double z = (observedReturn - mean) / stdDev;
      if(MathIsValidNumber(z))
         ZScoreBuffer[chartIndex] = z;
   }
}

//+------------------------------------------------------------------+
//| Initialization                                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   if(!InitializeTargetVolume())
   {
      Print("Market Probability Envelope: invalid input parameters.");
      return INIT_PARAMETERS_INCORRECT;
   }

   // DRAW_COLOR_LINE buffer order is data, color-index for each plot.
   if(!SetIndexBuffer(0, UpperBuffer,       INDICATOR_DATA) ||
      !SetIndexBuffer(1, UpperColorBuffer,  INDICATOR_COLOR_INDEX) ||
      !SetIndexBuffer(2, MedianBuffer,      INDICATOR_DATA) ||
      !SetIndexBuffer(3, MedianColorBuffer, INDICATOR_COLOR_INDEX) ||
      !SetIndexBuffer(4, LowerBuffer,       INDICATOR_DATA) ||
      !SetIndexBuffer(5, LowerColorBuffer,  INDICATOR_COLOR_INDEX) ||
      !SetIndexBuffer(6, ZScoreBuffer,      INDICATOR_DATA))
   {
      Print("Market Probability Envelope: failed to bind indicator buffers.");
      return INIT_FAILED;
   }

   // Explicit chronological indexing for all buffers.
   ArraySetAsSeries(UpperBuffer, false);
   ArraySetAsSeries(UpperColorBuffer, false);
   ArraySetAsSeries(MedianBuffer, false);
   ArraySetAsSeries(MedianColorBuffer, false);
   ArraySetAsSeries(LowerBuffer, false);
   ArraySetAsSeries(LowerColorBuffer, false);
   ArraySetAsSeries(ZScoreBuffer, false);

   for(int plot = 0; plot < 4; ++plot)
      PlotIndexSetDouble(plot, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   // The hidden plot remains available through CopyBuffer.
   PlotIndexSetInteger(3, PLOT_SHOW_DATA, false);

   IndicatorSetString(INDICATOR_SHORTNAME,
                      "Market Probability Envelope");

   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);

   ArrayResize(g_m1, 0);
   ArrayResize(g_sampleReturns, 0);
   ArrayResize(g_sampleWeights, 0);
   g_sampleCapacity = 0;
   g_cacheValid = false;
   g_cachedLastM1Time = 0;

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Main calculation                                                 |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
{
   if(rates_total < 2)
      return 0;

   // Chart input arrays are explicitly chronological.
   ArraySetAsSeries(time, false);

   bool fullRecalculation = (prev_calculated <= 0 ||
                             prev_calculated > rates_total);

   if(!RefreshM1Cache(fullRecalculation))
   {
      // Never leave stale values displayed after a failed history refresh.
      if(fullRecalculation)
         ClearRange(0, rates_total - 1);
      else
         ClearPoint(rates_total - 1);

      return fullRecalculation ? 0 : prev_calculated;
   }

   int first;
   if(fullRecalculation)
   {
      ClearRange(0, rates_total - 1);

      first = rates_total - MAX_CHART_BARS;
      if(first < 0)
         first = 0;
   }
   else
   {
      // Recalculate the current chart bar because a new closed M1 bar
      // may have appeared even while the chart timeframe bar is open.
      first = prev_calculated - 1;
      if(first < 0)
         first = 0;
   }

   for(int i = first; i < rates_total; ++i)
   {
      // A chart bar represents the M1 observation available at its close:
      // for historical bars use the next bar's open; for the live bar use
      // current server time. This keeps historical and live mapping aligned
      // on both M1 and higher chart timeframes.
      datetime referenceTime = (i < rates_total - 1)
                               ? time[i + 1]
                               : TimeCurrent();

      CalculatePoint(i, referenceTime);
   }

   return rates_total;
}

//+------------------------------------------------------------------+
//| Deinitialization                                                  |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   ArrayFree(g_m1);
   ArrayFree(g_sampleReturns);
   ArrayFree(g_sampleWeights);

   g_cacheValid = false;
   g_cachedLastM1Time = 0;
}
