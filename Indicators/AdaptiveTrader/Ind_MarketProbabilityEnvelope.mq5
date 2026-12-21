//+------------------------------------------------------------------+
//|                              Ind_MarketProbabilityEnvelope.mq5   |
//|                        Market Probability Envelope (MT5)         |
//|                                                                  |
//| Volume-weighted empirical distribution envelopes built from M1   |
//| log-returns. Does NOT assume normality. Asymmetric by design.    |
//+------------------------------------------------------------------+
#property strict
#property copyright "Market Probability Envelope"
#property version   "1.00"
#property indicator_chart_window
#property indicator_buffers 7
#property indicator_plots   3

//--- plot 0: Upper Envelope (color line)
#property indicator_label1  "Upper Envelope"
#property indicator_type1   DRAW_COLOR_LINE
#property indicator_color1  clrDodgerBlue, clrDimGray
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2

//--- plot 1: Median Line (color line)
#property indicator_label2  "Median Line"
#property indicator_type2   DRAW_COLOR_LINE
#property indicator_color2  clrGoldenrod, clrDimGray
#property indicator_style2  STYLE_SOLID
#property indicator_width2  1

//--- plot 2: Lower Envelope (color line)
#property indicator_label3  "Lower Envelope"
#property indicator_type3   DRAW_COLOR_LINE
#property indicator_color3  clrDodgerBlue, clrDimGray
#property indicator_style3  STYLE_SOLID
#property indicator_width3  2

//--- code-level colors (not user inputs)
#define COLOR_INSIDE_INDEX  0   // prominent
#define COLOR_OUTSIDE_INDEX 1   // subdued

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+
input double InpBaseVolume      = 5000.0;   // Base Volume
input int    InpVolumeStep      = 0;        // Volume Step
input double InpTailProbability = 2.5;      // Tail Probability (%, shared by both tails)

//+------------------------------------------------------------------+
//| Buffer indices                                                   |
//+------------------------------------------------------------------+
// Logical data outputs (4):
//   0 = Upper Envelope
//   1 = Median Line
//   2 = Lower Envelope
//   3 = Z-Score (not plotted)
// Color-index buffers (3, required by DRAW_COLOR_LINE):
//   4 = Upper color index
//   5 = Median color index
//   6 = Lower color index
#define BUF_UPPER        0
#define BUF_MEDIAN       1
#define BUF_LOWER        2
#define BUF_ZSCORE       3
#define BUF_UPPER_COLOR  4
#define BUF_MEDIAN_COLOR 5
#define BUF_LOWER_COLOR  6

//+------------------------------------------------------------------+
//| Globals                                                          |
//+------------------------------------------------------------------+
double  g_UpperBuf[];
double  g_MedianBuf[];
double  g_LowerBuf[];
double  g_ZScoreBuf[];
double  g_UpperColorBuf[];
double  g_MedianColorBuf[];
double  g_LowerColorBuf[];

// Cached M1 data
MqlRates g_m1[];
datetime g_lastCalcTime = 0;      // time of most recent fully-closed M1 bar used
bool     g_cacheValid  = false;

// Cached target volume (recomputed once at init)
double   g_targetVolume = 0.0;

//+------------------------------------------------------------------+
//| OnInit                                                           |
//+------------------------------------------------------------------+
int OnInit()
  {
   //--- validate inputs
   if(!ValidateInputs())
      return(INIT_PARAMETERS_INCORRECT);

   //--- compute target volume once
   g_targetVolume = InpBaseVolume * MathPow(1.6, (double)InpVolumeStep);

   //--- sanity on target volume
   if(!MathIsValidNumber(g_targetVolume) || g_targetVolume <= 0.0)
     {
      Print("MarketProbabilityEnvelope: invalid TargetVolume");
      return(INIT_PARAMETERS_INCORRECT);
     }

   //--- configure logical buffers
   SetIndexBuffer(BUF_UPPER,  g_UpperBuf,  INDICATOR_DATA);
   SetIndexBuffer(BUF_MEDIAN, g_MedianBuf, INDICATOR_DATA);
   SetIndexBuffer(BUF_LOWER,  g_LowerBuf,  INDICATOR_DATA);
   SetIndexBuffer(BUF_ZSCORE, g_ZScoreBuf, INDICATOR_CALCULATIONS);

   //--- configure color-index buffers
   SetIndexBuffer(BUF_UPPER_COLOR,  g_UpperColorBuf,  INDICATOR_COLOR_INDEX);
   SetIndexBuffer(BUF_MEDIAN_COLOR, g_MedianColorBuf, INDICATOR_COLOR_INDEX);
   SetIndexBuffer(BUF_LOWER_COLOR,  g_LowerColorBuf,  INDICATOR_COLOR_INDEX);

   //--- plot assignments
   PlotIndexSetInteger(0, PLOT_DRAW_TYPE, DRAW_COLOR_LINE);
   PlotIndexSetInteger(1, PLOT_DRAW_TYPE, DRAW_COLOR_LINE);
   PlotIndexSetInteger(2, PLOT_DRAW_TYPE, DRAW_COLOR_LINE);

   PlotIndexSetInteger(0, PLOT_COLOR_INDEXES, 2);
   PlotIndexSetInteger(1, PLOT_COLOR_INDEXES, 2);
   PlotIndexSetInteger(2, PLOT_COLOR_INDEXES, 2);

   //--- label & empty value
   PlotIndexSetString(0, PLOT_LABEL, "Upper Envelope");
   PlotIndexSetString(1, PLOT_LABEL, "Median Line");
   PlotIndexSetString(2, PLOT_LABEL, "Lower Envelope");

   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(1, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(2, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   //--- no drawing begin (color lines handle this)
   PlotIndexSetInteger(0, PLOT_SHOW_DATA, true);
   PlotIndexSetInteger(1, PLOT_SHOW_DATA, true);
   PlotIndexSetInteger(2, PLOT_SHOW_DATA, true);

   //--- reset cache
   g_cacheValid   = false;
   g_lastCalcTime = 0;

   IndicatorSetString(INDICATOR_SHORTNAME,
                      StringFormat("MarketProbabilityEnvelope(Base=%.1f, Step=%d, Tail=%.2f%%)",
                                   InpBaseVolume, InpVolumeStep, InpTailProbability));

   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| OnDeinit                                                         |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   ArrayFree(g_m1);
   ArrayFree(g_UpperBuf);
   ArrayFree(g_MedianBuf);
   ArrayFree(g_LowerBuf);
   ArrayFree(g_ZScoreBuf);
   ArrayFree(g_UpperColorBuf);
   ArrayFree(g_MedianColorBuf);
   ArrayFree(g_LowerColorBuf);
   g_cacheValid = false;
  }

//+------------------------------------------------------------------+
//| Input validation                                                 |
//+------------------------------------------------------------------+
bool ValidateInputs()
  {
   if(!MathIsValidNumber(InpBaseVolume) || InpBaseVolume <= 0.0)
     {
      Print("MarketProbabilityEnvelope: BaseVolume must be > 0");
      return(false);
     }
   if(InpVolumeStep < 0 || InpVolumeStep > 100)
     {
      Print("MarketProbabilityEnvelope: VolumeStep out of range [0,100]");
      return(false);
     }
   if(!MathIsValidNumber(InpTailProbability) ||
      InpTailProbability <= 0.0 || InpTailProbability >= 50.0)
     {
      Print("MarketProbabilityEnvelope: TailProbability must be in (0, 50)");
      return(false);
     }
   // prevent overflow of pow(1.6, step)
   double tv = InpBaseVolume * MathPow(1.6, (double)InpVolumeStep);
   if(!MathIsValidNumber(tv) || tv <= 0.0 || tv > 1e15)
     {
      Print("MarketProbabilityEnvelope: TargetVolume overflow / invalid");
      return(false);
     }
   return(true);
  }

//+------------------------------------------------------------------+
//| OnCalculate                                                      |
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
   //--- guard
   if(rates_total <= 0)
      return(0);

   //--- Determine the reference timestamp: the chart bar we are filling.
   //    For the newest (forming) chart bar, we must reference the most
   //    recent *fully closed* M1 candle that is strictly before the
   //    chart bar's close — i.e. M1 candles with time < time[rates_total-1]
   //    are eligible. The forming chart bar itself may be partially
   //    formed; we still want to give it a value based on the last
   //    closed M1 candle. Therefore the eligible M1 window ends at the
   //    last closed M1 candle whose time is < time[rates_total-1]
   //    (the current chart bar open time). Wait — this must be careful:
   //    we must not use any M1 candle that could belong to the *current*
   //    forming chart bar. The safest mapping: for chart index i,
   //    reference time = time[i]. We only use M1 candles with
   //    m1.time < time[i] (strictly). That guarantees no look-ahead.
   //
   //    For the newest forming chart bar (i = rates_total-1), that means
   //    M1 candles strictly before it — i.e. all fully closed M1 candles.
   //    Good.

   //--- refresh M1 cache if needed
   if(!RefreshM1Cache(time))
      return(prev_calculated);   // can't compute; keep previous

   //--- decide compute start
   int start;
   if(prev_calculated <= 0)
      start = 0;
   else
      start = prev_calculated - 1;
   if(start < 0)
      start = 0;

   //--- main loop
   for(int i = start; i < rates_total; i++)
     {
      // reset outputs to EMPTY
      g_UpperBuf[i]       = EMPTY_VALUE;
      g_MedianBuf[i]      = EMPTY_VALUE;
      g_LowerBuf[i]       = EMPTY_VALUE;
      g_ZScoreBuf[i]      = EMPTY_VALUE;
      g_UpperColorBuf[i]  = (double)COLOR_OUTSIDE_INDEX;
      g_MedianColorBuf[i] = (double)COLOR_OUTSIDE_INDEX;
      g_LowerColorBuf[i]  = (double)COLOR_OUTSIDE_INDEX;

      // reference time for this chart bar (bar open time)
      datetime refTime = time[i];

      // compute
      ComputeForChartBar(refTime, i);
     }

   return(rates_total);
  }

//+------------------------------------------------------------------+
//| RefreshM1Cache                                                   |
//|   Ensures g_m1 holds at least the M1 history needed. Since the   |
//|   target volume may be large, we request a generous window.     |
//+------------------------------------------------------------------+
bool RefreshM1Cache(const datetime &chartTime[])
  {
   // Determine newest chart bar open time
   int n = ArraySize(chartTime);
   if(n <= 0)
      return(false);

   datetime newestChartOpen = chartTime[n-1];

   // The newest M1 bar we may consider is the most recent *closed* M1
   // candle whose open time is <= newestChartOpen - 60 seconds.
   // Equivalently: its open time + 60 <= newestChartOpen.
   datetime newestUsableM1Open = newestChartOpen - 60;

   // If cache already covers this, and lastCalcTime >= newestUsableM1Open,
   // and we have new bar data, no need to refresh.
   if(g_cacheValid && g_lastCalcTime >= newestUsableM1Open && ArraySize(g_m1) > 0)
      return(true);

   // Request a generous window of M1 bars. We cap at INT_MAX-1.
   // 100k M1 bars ≈ 69 days of 24h trading. That is more than enough
   // for typical volume-based sampling; if not, we return false safely.
   int want = 1000; // 100000

   MqlRates tmp[];
   int copied = CopyRates(_Symbol, PERIOD_M1, 0, want, tmp);
   if(copied <= 0)
     {
      // not enough history at all
      return(false);
     }

   // Determine the last index in tmp that is a fully closed M1 bar
   // with open time <= newestUsableM1Open.
   int lastUsable = -1;
   for(int k = copied - 1; k >= 0; k--)
     {
      if(tmp[k].time <= newestUsableM1Open)
        {
         lastUsable = k;
         break;
        }
     }

   if(lastUsable < 1)
     {
      // no closed M1 bar available
      return(false);
     }

   // Copy [0 .. lastUsable] into g_m1 (series order from CopyRates is
   // oldest->newest with tmp[0] oldest? No: CopyRates returns bars in
   // ascending time order when start_pos=0,count=N: index 0 = oldest,
   // index N-1 = newest. Yes, that is MQL5 behavior for CopyRates.
   Comment("lastUsable: ",lastUsable);
   int cnt = lastUsable + 1;
   if(ArrayResize(g_m1, cnt) != cnt)
      return(false);

   for(int k = 0; k < cnt; k++)
      g_m1[k] = tmp[k];

   g_lastCalcTime = g_m1[cnt-1].time;
   g_cacheValid   = true;
   return(true);
  }

//+------------------------------------------------------------------+
//| ComputeForChartBar                                               |
//|   Build the weighted empirical distribution using M1 candles     |
//|   with time < refTime, accumulate until TargetVolume is reached, |
//|   then compute quantiles + Z-score and write to buffers.         |
//+------------------------------------------------------------------+
void ComputeForChartBar(const datetime refTime, const int chartIdx)
  {
   int m1Count = ArraySize(g_m1);
   if(m1Count < 2)
      return;

   // Find the index of the newest M1 bar with time < refTime.
   // g_m1 is ascending in time, so search from the end.
   int endIdx = -1;
   for(int k = m1Count - 1; k >= 0; k--)
     {
      if(g_m1[k].time < refTime)
        {
         endIdx = k;
         break;
        }
     }
   if(endIdx < 1)
      return; // need at least 2 M1 bars to form one return

   // Reference price: MidPrice of the newest eligible M1 candle
   double refMid = (g_m1[endIdx].high + g_m1[endIdx].low) * 0.5;
   if(!MathIsValidNumber(refMid) || refMid <= 0.0)
      return;

   // Walk backwards accumulating tick volume, collecting returns.
   // Return[i] = log(Mid[i] / Mid[i+1]) — so each return needs a pair.
   // We'll accumulate pairs: (return from bar k to bar k+1), weighted by
   // tick volume of bar k (the newer of the pair) per spec.
   //
   // Spec: "Each return observation must be weighted by the Tick Volume
   //        of its corresponding M1 candle." The corresponding candle
   //        for Return[i] = log(Mid[i]/Mid[i+1]) is bar i (the newer one).
   //
   // We walk k from endIdx down to endIdx-N+1, forming return for pair
   // (k, k-1)? No: Return[i] uses Mid[i] and Mid[i+1]. If we treat
   // i as the newer bar, we need Mid[i] and Mid[i+1] where i+1 is older.
   // In ascending array, that's g_m1[k] and g_m1[k-1] where k is the
   // newer index. So return_k = log(Mid_k / Mid_{k-1}). Weight = Vol_k.

   // Dynamic arrays for returns and weights
   // Estimate size; we'll grow as needed. To avoid realloc in loops
   // we reserve endIdx entries (max possible).
   int maxObs = endIdx; // maximum possible returns
   if(maxObs <= 0)
      return;

   double rets[];
   double wgts[];
   if(ArrayResize(rets, maxObs) != maxObs)
      return;
   if(ArrayResize(wgts, maxObs) != maxObs)
      return;

   int obsCount = 0;
   double cumVol = 0.0;
   bool reached = false;

   for(int k = endIdx; k >= 1; k--)
     {
      double midNewer = (g_m1[k].high   + g_m1[k].low)   * 0.5;
      double midOlder = (g_m1[k-1].high + g_m1[k-1].low) * 0.5;
      if(!MathIsValidNumber(midNewer) || !MathIsValidNumber(midOlder) ||
         midNewer <= 0.0 || midOlder <= 0.0)
         continue;

      double r = MathLog(midNewer / midOlder);
      if(!MathIsValidNumber(r))
         continue;

      long v = g_m1[k].tick_volume;
      if(v < 0)
         v = 0;

      rets[obsCount] = r;
      wgts[obsCount] = (double)v;
      obsCount++;

      cumVol += (double)v;

      if(cumVol >= g_targetVolume)
        {
         reached = true;
         break;
        }
     }

   if(!reached || obsCount <= 1)
      return; // insufficient volume -> leave EMPTY

   // Trim arrays
   if(ArrayResize(rets, obsCount) != obsCount)
      return;
   if(ArrayResize(wgts, obsCount) != obsCount)
      return;

   //--- total weight
   double totalW = 0.0;
   for(int k = 0; k < obsCount; k++)
      totalW += wgts[k];
   if(totalW <= 0.0)
      return;

   //--- weighted quantiles
   double pLower = InpTailProbability / 100.0;
   double pMedian = 0.50;
   double pUpper = 1.0 - InpTailProbability / 100.0;

   double qLower, qMedian, qUpper;
   if(!WeightedQuantile(rets, wgts, totalW, pLower,  qLower))
      return;
   if(!WeightedQuantile(rets, wgts, totalW, pMedian, qMedian))
      return;
   if(!WeightedQuantile(rets, wgts, totalW, pUpper,  qUpper))
      return;

   //--- weighted mean & std dev for Z-score
   double mean = 0.0;
   for(int k = 0; k < obsCount; k++)
      mean += rets[k] * wgts[k];
   mean /= totalW;

   double var = 0.0;
   for(int k = 0; k < obsCount; k++)
     {
      double d = rets[k] - mean;
      var += wgts[k] * d * d;
     }
   var /= totalW;

   double stddev = MathSqrt(var);

   // Latest closed return = return from endIdx to endIdx-1
   double latestRet = MathLog(
                         ((g_m1[endIdx].high   + g_m1[endIdx].low)   * 0.5) /
                         ((g_m1[endIdx-1].high + g_m1[endIdx-1].low) * 0.5)
                      );

   double zscore = EMPTY_VALUE;
   if(MathIsValidNumber(stddev) && stddev > 0.0 && MathIsValidNumber(latestRet))
      zscore = (latestRet - mean) / stddev;

   //--- map to price
   double upper  = refMid * MathExp(qUpper);
   double median = refMid * MathExp(qMedian);
   double lower  = refMid * MathExp(qLower);

   if(!MathIsValidNumber(upper) || !MathIsValidNumber(median) || !MathIsValidNumber(lower))
      return;

   //--- write buffers
   g_UpperBuf[chartIdx]  = upper;
   g_MedianBuf[chartIdx] = median;
   g_LowerBuf[chartIdx]  = lower;
   g_ZScoreBuf[chartIdx] = zscore;

   //--- color classification
   int cidx = (refMid >= lower && refMid <= upper)
              ? COLOR_INSIDE_INDEX : COLOR_OUTSIDE_INDEX;

   g_UpperColorBuf[chartIdx]  = (double)cidx;
   g_MedianColorBuf[chartIdx] = (double)cidx;
   g_LowerColorBuf[chartIdx]  = (double)cidx;
  }

//+------------------------------------------------------------------+
//| WeightedQuantile                                                 |
//|   Sorts a working copy of returns (with weights) and returns the |
//|   first observation whose cumulative weight >= p * totalWeight.  |
//+------------------------------------------------------------------+
bool WeightedQuantile(const double &rets[],
                      const double &wgts[],
                      const double  totalW,
                      const double  p,
                      double       &out)
  {
   int n = ArraySize(rets);
   if(n <= 0 || n != ArraySize(wgts) || totalW <= 0.0)
      return(false);

   // Build index array, sort by return value
   int idx[];
   if(ArrayResize(idx, n) != n)
      return(false);
   for(int k = 0; k < n; k++)
      idx[k] = k;

   // Sort using insertion sort on small arrays would be O(n^2); use
   // a simple index sort via ArraySort on a packed key is not possible
   // directly. We'll implement a stable quicksort on indices.
   SortIndicesByValue(rets, idx, 0, n - 1);

   double targetW = p * totalW;
   if(targetW <= 0.0)
     {
      out = rets[idx[0]];
      return(true);
     }

   double cum = 0.0;
   for(int k = 0; k < n; k++)
     {
      cum += wgts[idx[k]];
      if(cum >= targetW)
        {
         out = rets[idx[k]];
         return(true);
        }
     }

   // Fallback (should not happen with targetW <= totalW)
   out = rets[idx[n-1]];
   return(true);
  }

//+------------------------------------------------------------------+
//| SortIndicesByValue — quicksort on indices by rets[] ascending    |
//+------------------------------------------------------------------+
void SortIndicesByValue(const double &vals[], int &idx[], int lo, int hi)
  {
   if(lo >= hi)
      return;

   // median-of-three pivot
   int mid = lo + (hi - lo) / 2;
   double a = vals[idx[lo]];
   double b = vals[idx[mid]];
   double c = vals[idx[hi]];
   double pivot;
   if((a <= b && b <= c) || (c <= b && b <= a))
      pivot = b;
   else if((b <= a && a <= c) || (c <= a && a <= b))
      pivot = a;
   else
      pivot = c;

   int i = lo, j = hi;
   while(i <= j)
     {
      while(vals[idx[i]] < pivot) i++;
      while(vals[idx[j]] > pivot) j--;
      if(i <= j)
        {
         int t = idx[i];
         idx[i] = idx[j];
         idx[j] = t;
         i++;
         j--;
        }
     }
   if(lo < j) SortIndicesByValue(vals, idx, lo, j);
   if(i < hi) SortIndicesByValue(vals, idx, i, hi);
  }

//+------------------------------------------------------------------+