//+------------------------------------------------------------------+
//|                                  SelfOptimizerBands-Export.mq5   |
//|                                      Copyright 2026, Mehdi Safar |
//|                         https://www.mql5.com/en/users/lzurawski1 |
//+------------------------------------------------------------------+
//|                                                                  |
//| Self-optimising regression bands on the applied price.           |
//|                                                                  |
//| Polynomial or cubic B-spline fit over the last InpPeriod bars,   |
//| with a volatility band around the middle line. The fit is        |
//| anchored to the newest closed bar, so the window repaints on     |
//| every candle.                                                    |
//|                                                                  |
//| Buffers: 0 middle, 2 upper, 4 lower (+ colour 1, 3, 5).          |
//| Calculations: 6 slope, 7 curvature, 8 degree (spans if spline),  |
//| 9 residual scale (noise), 10 band half width.                    |
//|                                                                  |
//| A regression describes past prices, not a forecast.              |
//| No guarantee of profit; test before use.                         |
//|                                                                  |
//+------------------------------------------------------------------+

#property copyright "Copyright 2026, Mehdi Safar"
#property link      "https://www.mql5.com/en/users/lzurawski1"
#property version   "6.04"
#property description "Self-optimising polynomial/B-spline bands."
#property description "Auto degree, optional dynamic period, one fit per candle."

#property indicator_chart_window
#property indicator_buffers 11
#property indicator_plots   3

//--- 1 middle
#property indicator_label1  "SOB middle"
#property indicator_type1   DRAW_COLOR_LINE
#property indicator_color1  clrLime,clrRed,clrSilver
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2
//--- 2 upper
#property indicator_label2  "SOB upper"
#property indicator_type2   DRAW_COLOR_LINE
#property indicator_color2  clrLime,clrRed,clrSilver,clrGold
#property indicator_style2  STYLE_DOT
#property indicator_width2  1
//--- 3 lower
#property indicator_label3  "SOB lower"
#property indicator_type3   DRAW_COLOR_LINE
#property indicator_color3  clrLime,clrRed,clrSilver,clrGold
#property indicator_style3  STYLE_DOT
#property indicator_width3  1

//--- activity based fit window (single-file build: CDynamicPeriod inlined)
//--- Source: DynamicPeriod.mqh (author's own include, inlined verbatim)
//--- Unit: minute target (<= SOB_DYN_MAX_MIN) in, bars out via DynWindowBars()

class CDynamicPeriod
{
private:
   string m_symbol;

   int    m_target_period;
   int    m_day_period;
   double m_current_location;

   // Expected tick volume for each minute of the day.
   double m_volume_profile[1440];

   // Global average and required volume.
   double m_average_volume_per_minute;
   double m_required_volume;

   bool m_global_initialized;

   // Time tracking.
   datetime m_current_bar_time;
   datetime m_last_processed_minute;

   int m_effective_period;

   // ---------------------------------------------------------
   // Get minute of day: 0 ... 1439
   // ---------------------------------------------------------
   int GetMinuteOfDay(datetime time)
   {
      MqlDateTime dt;
      TimeToStruct(time, dt);

      return dt.hour * 60 + dt.min;
   }

   // ---------------------------------------------------------
   // Update one minute-of-day profile entry.
   // ---------------------------------------------------------
   void UpdateProfile(int minute, double volume)
   {
      double alpha = 1.0 / m_day_period;

      m_volume_profile[minute] =
         m_volume_profile[minute] * (1.0 - alpha)
         + volume * alpha;
   }

   // ---------------------------------------------------------
   // Update global average.
   // Only actual candles are processed.
   // ---------------------------------------------------------
   void UpdateGlobalAverage(double volume)
   {
      if(!m_global_initialized)
      {
         m_average_volume_per_minute = volume;
         m_global_initialized = true;
      }
      else
      {
         double alpha =
            1.0 / ((double)m_day_period * 1440.0);

         m_average_volume_per_minute =
            m_average_volume_per_minute * (1.0 - alpha)
            + volume * alpha;
      }

      m_required_volume =
         m_average_volume_per_minute * m_target_period;
   }

   // ---------------------------------------------------------
   // Process one elapsed clock minute.
   // ---------------------------------------------------------
   void ProcessMinute(
      datetime minute_time,
      bool candle_exists,
      double volume
   )
   {
      int minute = GetMinuteOfDay(minute_time);

      // Profile always updates.
      // Missing candle = zero volume.
      UpdateProfile(
         minute,
         candle_exists ? volume : 0.0
      );

      // Global average only updates with actual candles.
      if(candle_exists)
         UpdateGlobalAverage(volume);
   }

   // ---------------------------------------------------------
   // Initialize historical averages.
   //
   // 1. Retrieve last day_period completed D1 candles.
   // 2. Retrieve M1 candles separately for each D1 interval.
   // 3. Inspect every M1 candle.
   // ---------------------------------------------------------
   void InitializeHistory(datetime current_d1_open)
   {
      double profile_sums[1440];

      ArrayInitialize(profile_sums, 0.0);
      ArrayInitialize(m_volume_profile, 0.0);

      double global_volume_sum = 0.0;
      long global_candle_count = 0;

      // Retrieve completed D1 candles.
      MqlRates daily_rates[];

      ArraySetAsSeries(daily_rates, false);

      int daily_count = CopyRates(
         m_symbol,
         PERIOD_D1,
         1,
         m_day_period,
         daily_rates
      );

      if(daily_count < 0)
         daily_count = 0;

      // Process each available historical day.
      for(int d = 0; d < daily_count; d++)
      {
         datetime day_start = daily_rates[d].time;

         // End boundary is the next D1 candle's opening time.
         datetime day_end;

         if(d + 1 < daily_count)
         {
            day_end = daily_rates[d + 1].time;
         }
         else
         {
            // Most recent completed D1 candle ends
            // when the current D1 candle begins.
            day_end = current_d1_open;
         }

         if(day_end <= day_start)
            continue;

         MqlRates minute_rates[];

         ArraySetAsSeries(minute_rates, false);

         int minute_count = CopyRates(
            m_symbol,
            PERIOD_M1,
            day_start,
            day_end - 1,
            minute_rates
         );

         if(minute_count <= 0)
            continue;

         // Inspect every retrieved M1 candle.
         for(int i = 0; i < minute_count; i++)
         {
            datetime candle_time = minute_rates[i].time;

            // Verify candle belongs to this D1 interval.
            if(candle_time < day_start ||
               candle_time >= day_end)
               continue;

            int minute = GetMinuteOfDay(candle_time);

            double volume =
               (double)minute_rates[i].tick_volume;

            // Daily profile initialization.
            profile_sums[minute] += volume;

            // Global average initialization.
            global_volume_sum += volume;
            global_candle_count++;
         }
      }

      // Initialize profile using SMA.
      // Missing days and missing minutes contribute zero.
      // Always divide by requested day_period.
      for(int minute = 0; minute < 1440; minute++)
      {
         m_volume_profile[minute] =
            profile_sums[minute] / m_day_period;
      }

      // Initialize global average using actual candles only.
      if(global_candle_count > 0)
      {
         m_average_volume_per_minute =
            global_volume_sum / global_candle_count;

         m_global_initialized = true;
      }
      else
      {
         m_average_volume_per_minute = 0.0;
         m_global_initialized = false;
      }

      m_required_volume =
         m_average_volume_per_minute * m_target_period;
   }

   // ---------------------------------------------------------
   // Process all elapsed clock minutes.
   //
   // Missing M1 candles update profile with zero.
   // Actual M1 candles update both averages.
   //
   // Returns false if MT5 history retrieval fails.
   // ---------------------------------------------------------
   bool ProcessElapsedMinutes(datetime last_completed)
   {
      datetime first_unprocessed =
         m_last_processed_minute + 60;

      if(first_unprocessed > last_completed)
         return true;

      MqlRates rates[];

      ArraySetAsSeries(rates, false);

      int copied = CopyRates(
         m_symbol,
         PERIOD_M1,
         first_unprocessed,
         last_completed,
         rates
      );

      if(copied < 0)
         return false;

      int rate_index = 0;

      // Process every elapsed clock minute.
      for(datetime minute_time = first_unprocessed;
          minute_time <= last_completed;
          minute_time += 60)
      {
         // Skip older rates, if any.
         while(rate_index < copied &&
               rates[rate_index].time < minute_time)
         {
            rate_index++;
         }

         bool candle_exists = false;
         double volume = 0.0;

         if(rate_index < copied &&
            rates[rate_index].time == minute_time)
         {
            candle_exists = true;

            volume = (double)rates[rate_index].tick_volume;

            rate_index++;
         }

         ProcessMinute(
            minute_time,
            candle_exists,
            volume
         );

         m_last_processed_minute = minute_time;
      }

      return true;
   }

   // ---------------------------------------------------------
   // Calculate effective period.
   //
   // Current candle is always included.
   // +100 = backward only.
   // -100 = forward only.
   //   0 = approximately centered.
   // ---------------------------------------------------------
   int CalculateEffectivePeriod()
   {
      if(m_required_volume <= 0.0)
         return m_target_period;

      datetime current_time =
         iTime(m_symbol, PERIOD_M1, 0);

      if(current_time <= 0)
         return m_target_period;

      int current_minute = GetMinuteOfDay(current_time);

      double accumulated_volume =
         m_volume_profile[current_minute];

      if(accumulated_volume >= m_required_volume)
         return 1;

      double backward_ratio =
         (m_current_location + 100.0) / 200.0;

      int previous_backward = 0;
      int previous_forward = 0;

      for(int length = 2; length <= 1440; length++)
      {
         int backward = (int)MathRound(
            (length - 1) * backward_ratio
         );

         int forward = length - 1 - backward;

         // Add newly included backward candle.
         if(backward > previous_backward)
         {
            int minute =
               (current_minute - backward + 1440) % 1440;

            accumulated_volume += m_volume_profile[minute];
         }

         // Add newly included forward candle.
         if(forward > previous_forward)
         {
            int minute =
               (current_minute + forward) % 1440;

            accumulated_volume += m_volume_profile[minute];
         }

         if(accumulated_volume >= m_required_volume)
            return length;

         previous_backward = backward;
         previous_forward = forward;
      }

      return 1440;
   }

public:

   // ---------------------------------------------------------
   // Constructor
   // ---------------------------------------------------------
   CDynamicPeriod()
   {
      m_symbol = "";

      m_target_period = 15;
      m_day_period = 10;
      m_current_location = 0.0;

      m_average_volume_per_minute = 0.0;
      m_required_volume = 0.0;

      m_global_initialized = false;

      m_current_bar_time = 0;
      m_last_processed_minute = 0;

      m_effective_period = 15;

      ArrayInitialize(m_volume_profile, 0.0);
   }

   // ---------------------------------------------------------
   // Initialize
   // ---------------------------------------------------------
   bool Init(
      string symbol = "",
      int target_period = 15,
      int day_period = 10,
      double current_candle_location_in_window = 0.0
   )
   {
      m_symbol = (symbol == "") ? _Symbol : symbol;

      m_target_period = MathMax(1, target_period);
      m_day_period = MathMax(1, day_period);

      m_current_location = MathMax(
         -100.0,
         MathMin(100.0, current_candle_location_in_window)
      );

      m_average_volume_per_minute = 0.0;
      m_required_volume = 0.0;

      m_global_initialized = false;

      m_current_bar_time = 0;
      m_last_processed_minute = 0;

      m_effective_period = m_target_period;

      ArrayInitialize(m_volume_profile, 0.0);

      datetime current_bar =
         iTime(m_symbol, PERIOD_M1, 0);

      datetime current_d1_open =
         iTime(m_symbol, PERIOD_D1, 0);

      if(current_bar <= 0 || current_d1_open <= 0)
         return false;

      // Initialize from completed D1 candles and their M1 data.
      InitializeHistory(current_d1_open);

      // The historical initialization ends before the
      // current D1 session. Process its elapsed M1 minutes
      // using live EMA updates.
      m_last_processed_minute =
         current_d1_open - 60;

      if(!ProcessElapsedMinutes(current_bar - 60))
      {
         // Keep the unprocessed time so Update() can retry.
      }

      m_current_bar_time = current_bar;

      m_effective_period = CalculateEffectivePeriod();

      return true;
   }

   // ---------------------------------------------------------
   // Update
   // Call from OnTick().
   // ---------------------------------------------------------
   void Update()
   {
      datetime current_bar =
         iTime(m_symbol, PERIOD_M1, 0);

      if(current_bar <= 0)
         return;

      datetime previous_bar_time = m_current_bar_time;
      datetime previous_processed = m_last_processed_minute;

      // Process any elapsed minutes, even if history
      // retrieval failed during an earlier attempt.
      if(!ProcessElapsedMinutes(current_bar - 60))
         return;

      m_current_bar_time = current_bar;

      // Recalculate only when a new bar appears or
      // previously unavailable history was processed.
      if(current_bar != previous_bar_time ||
         m_last_processed_minute != previous_processed)
      {
         m_effective_period = CalculateEffectivePeriod();
      }
   }

   // ---------------------------------------------------------
   // Getters
   // ---------------------------------------------------------
   int GetEffectivePeriod()
   {
      return m_effective_period;
   }

   double GetAverageTickVolumePerMinute()
   {
      return m_average_volume_per_minute;
   }

   double GetRequiredTickVolume()
   {
      return m_required_volume;
   }
};

//+------------------------------------------------------------------+
//| Enumerations                                                     |
//+------------------------------------------------------------------+
enum ENUM_SOB_MODEL {
   SOB_POLY   = 0,   // Polynomial
   SOB_SPLINE = 1    // Cubic B-spline (piecewise segments)
};

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+
input group "Model"
input ENUM_SOB_MODEL     InpModel        = SOB_POLY;   // Model
input int                InpPeriod       = 240;        // Window, bars
input int                InpMaxDegree    = 5;          // Max Degree
input bool               InpAutoDegree   = true;       // Auto Degree

input group "Dynamic window"
input bool               InpUseDynamicPeriod = false;  // Dynamic Period

input group "Bands"
input double             InpBandMult     = 2.0;        // Band width

input group "Info"
input bool               InpShowInfo     = true;       // Show info panel
input int                InpInfoX        = 12;         // Panel X, px (<0 = from right)
input int                InpInfoY        = 50;         // Panel Y, px (<0 = from bottom)

//+------------------------------------------------------------------+
//| Constants and state                                              |
//+------------------------------------------------------------------+
#define SOB_MAX_DEGREE   8      // hard limit for degree / span count
#define SOB_FLAT_BAND    0.25   // drift below this share of the band over the window = flat
#define SOB_PIVOT_EPS    1e-12  // pivot threshold for the dense solver
#define SOB_CV_TOL       0.002  // relative validation gain required to change degree/spans
#define SOB_CV_FOLDS     4      // walk-forward validation blocks
#define SOB_DYN_DAYS     10     // days of tick-volume profile for the dynamic window
#define SOB_DYN_LOCATION 0.0    // dynamic window candle location, -100..+100
#define SOB_INFO_LINES   4
#define SOB_INFO_LINE_H  16     // pixels between info panel lines
#define SOB_DYN_MAX_MIN  1440   // CDynamicPeriod cannot look past one day
#define SOB_MAX_BARS     20000  // hard cap for the fit window, bars

//--- indicator buffers
double mBuf[], mCol[];        // 0,1
double uBuf[], uCol[];        // 2,3
double lBuf[], lCol[];        // 4,5
double slopeBuf[], curvBuf[], levelBuf[], scaleBuf[], bandBuf[];   // 6..10

//--- model state (valid after a successful FitWindow)
double g_coef[];              // model coefficients
double g_knot[];              // spline knot vector
int    g_nknot  = 0;
int    g_ncoef  = 0;
int    g_knot_spans = -1;     // span count the current knot vector belongs to
int    g_level  = 1;          // degree or span count
double g_yref   = 0.0;
double g_half   = 1.0;        // half width of the window in bars
double g_scale  = 1.0;        // 1 / g_half : du per bar
double g_band   = 0.0;        // band half width in price units
double g_resid  = 0.0;        // residual scale in price units
double g_cv_mse = 0.0;        // held-out MSE of the chosen degree/spans
int    g_prev_level = 0;      // previous bar degree/spans (hysteresis)
double g_mom[2 * SOB_MAX_DEGREE + 1];
double g_rhs[SOB_MAX_DEGREE + 1];

//--- per-window evaluation cache (capacity grows to the largest window)
double g_pv[];                // model value per window bar
double g_slope[];             // slope per window bar
double g_curv[];              // curvature per window bar

//--- last painted region, used to blank only what fell out of the window
int    g_paint_first = -1;
int    g_paint_to    = -1;

//--- validated inputs
ENUM_SOB_MODEL      g_model        = SOB_POLY;
int                 g_period       = 240;
int                 g_max_degree   = 5;
bool                g_auto_degree  = true;
double              g_mult         = 2.0;
string              g_short_name   = "SOB";
string              g_obj_prefix   = "SOB_INFO_";
bool                g_show_info    = true;
int                 g_info_x       = 12;
int                 g_info_y       = 50;
ENUM_BASE_CORNER    g_info_corner  = CORNER_LEFT_UPPER;
ENUM_ANCHOR_POINT   g_info_anchor  = ANCHOR_LEFT_UPPER;

//--- runtime guards
int  g_last_rates   = -1;

//--- dynamic fit window (Include/DynamicPeriod.mqh)
CDynamicPeriod g_dyn;
bool   g_use_dyn      = false;   // validated InpUseDynamicPeriod
int    g_dyn_target   = 240;     // minute target fed to CDynamicPeriod, <= 1440
int    g_base_period  = 240;     // window requested by the user, bars
int    g_min_period   = 10;      // lower bound for the fit window, bars

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+
int IMin(const int a, const int b) {
   return(a < b ? a : b);
}
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
int IMax(const int a, const int b) {
   return(a > b ? a : b);
}
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
double DMax(const double a, const double b) {
   return(a > b ? a : b);
}

//+------------------------------------------------------------------+
//| Dynamic window helpers                                           |
//+------------------------------------------------------------------+
//--- the model only covers one day of clock time; anything longer is
//--- used as-is, without consulting it.
bool DynApplicable() {
   const int sec = PeriodSeconds(_Period);
   if(sec <= 0)
      return(false);
   return((double)g_base_period * (double)sec / 60.0 <= (double)SOB_DYN_MAX_MIN);
}

//--- minute target fed to CDynamicPeriod.
//--- The model keeps a 1440-slot minute-of-day profile and can never
//--- return more than one day of clock time, so the request is clamped
//--- there; the real window size is carried by g_base_period.
int DynTargetMinutes() {
   const int sec = PeriodSeconds(_Period);
   if(sec <= 0)
      return(SOB_DYN_MAX_MIN);
   int req = (int)MathRound((double)g_base_period * (double)sec / 60.0);
   if(req < 1)
      req = 1;
   if(req > SOB_DYN_MAX_MIN)
      req = SOB_DYN_MAX_MIN;
   return(req);
}

//--- map the model answer back to chart bars.
//--- bars = base * effective / target keeps the activity ratio.
//--- windows longer than one day never reach this point: they bypass
//--- the model and keep the requested bar count.
int DynWindowBars(const int effective_minutes, const int target_minutes) {
   if(target_minutes <= 0 || effective_minutes <= 0)
      return(g_base_period);
   double bars = (double)g_base_period * (double)effective_minutes / (double)target_minutes;
   int out = (int)MathRound(bars);
   if(out < g_min_period)
      out = g_min_period;
   if(out > SOB_MAX_BARS)
      out = SOB_MAX_BARS;
   return(out);
}

//+------------------------------------------------------------------+
//| Dense linear solve with partial pivoting, a is m*m row major     |
//+------------------------------------------------------------------+
bool SolveDense(const double &a_in[], const double &b_in[], const int m, double &x[]) {
   double a[(SOB_MAX_DEGREE + 4) * (SOB_MAX_DEGREE + 4)];
   double b[SOB_MAX_DEGREE + 4];
   if(m <= 0 || m > SOB_MAX_DEGREE + 4)
      return(false);
   for(int i = 0; i < m * m; i++)
      a[i] = a_in[i];
   for(int i = 0; i < m; i++) {
      b[i] = b_in[i];
      if(!MathIsValidNumber(b[i]))
         return(false);
   }

   for(int c = 0; c < m; c++) {
      int    piv = c;
      double mag = MathAbs(a[c * m + c]);
      for(int r = c + 1; r < m; r++) {
         const double v = MathAbs(a[r * m + c]);
         if(v > mag) {
            mag = v;
            piv = r;
         }
      }
      if(mag < SOB_PIVOT_EPS)
         return(false);
      if(piv != c) {
         for(int j = c; j < m; j++) {
            const double t = a[c * m + j];
            a[c * m + j] = a[piv * m + j];
            a[piv * m + j] = t;
         }
         const double tb = b[c];
         b[c] = b[piv];
         b[piv] = tb;
      }
      const double p = a[c * m + c];
      for(int r = c + 1; r < m; r++) {
         const double f = a[r * m + c] / p;
         if(f == 0.0)
            continue;
         for(int j = c; j < m; j++)
            a[r * m + j] -= f * a[c * m + j];
         b[r] -= f * b[c];
      }
   }

   if(ArraySize(x) != m)
      ArrayResize(x, m);
   for(int i = m - 1; i >= 0; i--) {
      double s = b[i];
      for(int j = i + 1; j < m; j++)
         s -= a[i * m + j] * x[j];
      if(MathAbs(a[i * m + i]) < SOB_PIVOT_EPS)
         return(false);
      x[i] = s / a[i * m + i];
      if(!MathIsValidNumber(x[i]))
         return(false);
   }
   return(true);
}

//+------------------------------------------------------------------+
//| POLYNOMIAL MODEL                                                 |
//+------------------------------------------------------------------+
double PolyEval(const double &coef[], const int degree, const double u,
                double &d1, double &d2) {
   const int terms = IMin(ArraySize(coef), degree + 1);
   double value = 0.0, a1 = 0.0, a2 = 0.0;
   double pk = 1.0, pk1 = 0.0, pk2 = 0.0;
   for(int k = 0; k < terms; k++) {
      value += coef[k] * pk;
      if(k >= 1)
         a1 += (double)k * coef[k] * pk1;
      if(k >= 2)
         a2 += (double)k * (double)(k - 1) * coef[k] * pk2;
      pk2 = pk1;
      pk1 = pk;
      pk  = pk * u;
   }
   d1 = a1;
   d2 = a2;
   return(value);
}

//--- poly moments over the window, optionally skipping [skip_from, skip_to)
bool PolyMoments(const double &src[], const int first, const int n,
                 const int skip_from, const int skip_to, const int powers) {
   ArrayInitialize(g_mom, 0.0);
   ArrayInitialize(g_rhs, 0.0);
   int used = 0;
   for(int j = 0; j < n; j++) {
      if(j >= skip_from && j < skip_to)
         continue;
      const double u = ((double)j - g_half) * g_scale;
      const double y = src[first + j] - g_yref;
      if(!MathIsValidNumber(y))
         return(false);
      double pw = 1.0;
      for(int k = 0; k <= 2 * powers; k++) {
         g_mom[k] += pw;
         pw *= u;
      }
      pw = 1.0;
      for(int k = 0; k <= powers; k++) {
         g_rhs[k] += y * pw;
         pw *= u;
      }
      used++;
   }
   return(used > powers + 2);
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool FitPoly(const double &src[], const int first, const int n,
             const int skip_from, const int skip_to, const int degree,
             double &coef[]) {
   const int m = degree + 1;
   if(m > SOB_MAX_DEGREE + 1)
      return(false);
   if(!PolyMoments(src, first, n, skip_from, skip_to, degree))
      return(false);
   double a[(SOB_MAX_DEGREE + 4) * (SOB_MAX_DEGREE + 4)];
   double b[SOB_MAX_DEGREE + 4];
   for(int i = 0; i < m; i++) {
      for(int j = 0; j < m; j++)
         a[i * m + j] = g_mom[i + j];
      b[i] = g_rhs[i];
   }
   return(SolveDense(a, b, m, coef));
}

//+------------------------------------------------------------------+
//| CUBIC B-SPLINE MODEL (clamped uniform knots on [-1,+1])          |
//+------------------------------------------------------------------+
bool BuildKnots(const int spans) {
   const int nk = spans + 7;
   if(g_knot_spans == spans && ArraySize(g_knot) == nk) {
      g_nknot = nk;                 // cached: same span count, same knots
      g_ncoef = spans + 3;
      return(g_ncoef <= SOB_MAX_DEGREE + 4);
   }
   ArrayResize(g_knot, nk);
   for(int i = 0; i < 4; i++) {
      g_knot[i] = -1.0;
      g_knot[nk - 1 - i] = 1.0;
   }
   for(int i = 4; i <= spans + 2; i++)
      g_knot[i] = -1.0 + 2.0 * (double)(i - 3) / (double)spans;
   g_nknot = nk;
   g_ncoef = spans + 3;
   g_knot_spans = spans;
   return(g_ncoef <= SOB_MAX_DEGREE + 4);
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
int FindSpan(const double u) {
   const int n = g_ncoef - 1;
   if(u <= g_knot[3])
      return(3);
   if(u >= g_knot[n + 1])
      return(n);
   int low = 3, high = n + 1;
   int mid = (low + high) / 2;
   while(u < g_knot[mid] || u >= g_knot[mid + 1]) {
      if(u < g_knot[mid])
         high = mid;
      else
         low = mid;
      mid = (low + high) / 2;
   }
   return(mid);
}

//--- four non-zero cubic basis values N_{span-3}..N_{span}
void BasisFuns(const double u, const int span, double &N[]) {
   double left[5], right[5];
   N[0] = 1.0;
   for(int j = 1; j <= 3; j++) {
      left[j]  = u - g_knot[span + 1 - j];
      right[j] = g_knot[span + j] - u;
      double saved = 0.0;
      for(int r = 0; r < j; r++) {
         const double den = right[r + 1] + left[j - r];
         const double temp = (den != 0.0 ? N[r] / den : 0.0);
         N[r] = saved + right[r + 1] * temp;
         saved = left[j - r] * temp;
      }
      N[j] = saved;
   }
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
double SplineEvalArr(const double u, const double &coef[]) {
   double N[5];
   int span = FindSpan(u);
   BasisFuns(u, span, N);
   double v = 0.0;
   const int nc = ArraySize(coef);
   for(int i = 0; i < 4; i++) {
      const int idx = span - 3 + i;
      if(idx >= 0 && idx < nc)
         v += coef[idx] * N[i];
   }
   return(v);
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
double SplineEval(const double u) {
   return(SplineEvalArr(u, g_coef));
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool FitSpline(const double &src[], const int first, const int n,
               const int skip_from, const int skip_to, const int spans,
               double &coef[]) {
   if(spans < 1 || spans > SOB_MAX_DEGREE)
      return(false);
   if(!BuildKnots(spans))
      return(false);
   const int m = g_ncoef;
   double a[(SOB_MAX_DEGREE + 4) * (SOB_MAX_DEGREE + 4)];
   double b[SOB_MAX_DEGREE + 4];
   ArrayInitialize(a, 0.0);
   ArrayInitialize(b, 0.0);

   double N[5];
   int used = 0;
   for(int j = 0; j < n; j++) {
      if(j >= skip_from && j < skip_to)
         continue;
      const double u = ((double)j - g_half) * g_scale;
      const double y = src[first + j] - g_yref;
      if(!MathIsValidNumber(y))
         return(false);
      const int span = FindSpan(u);
      BasisFuns(u, span, N);
      for(int r = 0; r < 4; r++) {
         const int i = span - 3 + r;
         if(i < 0 || i >= m)
            continue;
         b[i] += y * N[r];
         for(int c = 0; c < 4; c++) {
            const int k = span - 3 + c;
            if(k < 0 || k >= m)
               continue;
            a[i * m + k] += N[r] * N[c];
         }
      }
      used++;
   }
   if(used < m + 2)
      return(false);
   return(SolveDense(a, b, m, coef));
}

//+------------------------------------------------------------------+
//| Model evaluation in u space, derivatives wrt u                   |
//+------------------------------------------------------------------+
double ModelEval(const double u, double &d1, double &d2) {
   if(g_model == SOB_POLY)
      return(PolyEval(g_coef, g_level, u, d1, d2));

//--- spline: central differences, one sided at the ends
   const double h = 1e-3;
   if(u + h <= 1.0) {
      const double v0 = SplineEval(u);
      const double vp = SplineEval(u + h);
      const double vm = SplineEval(u - h);
      d1 = (vp - vm) / (2.0 * h);
      d2 = (vp - 2.0 * v0 + vm) / (h * h);
      return(v0);
   }
   const double v0 = SplineEval(u);
   const double v1 = SplineEval(u - h);
   const double v2 = SplineEval(u - 2.0 * h);
   d1 = (3.0 * v0 - 4.0 * v1 + v2) / (2.0 * h);
   d2 = (v0 - 2.0 * v1 + v2) / (h * h);
   return(v0);
}

//+------------------------------------------------------------------+
//| Model evaluation cache                                           |
//| Capacity grows once to the largest window seen and is then       |
//| reused for every candle (no reallocation in the steady state).   |
//+------------------------------------------------------------------+
bool EnsureCache(const int n) {
   if(ArraySize(g_pv) >= n)
      return(true);
   if(ArrayResize(g_pv, n) <= 0)
      return(false);
   if(ArrayResize(g_slope, n) <= 0)
      return(false);
   if(ArrayResize(g_curv, n) <= 0)
      return(false);
   return(true);
}

//+------------------------------------------------------------------+
//| Evaluate the fitted model once over the window: cached values,   |
//| cached slope/curvature and the residual RMS of the fit.          |
//+------------------------------------------------------------------+
bool EvaluateWindow(const double &src[], const int first, const int n) {
   if(!EnsureCache(n))
      return(false);
   double sse = 0.0;
   for(int j = 0; j < n; j++) {
      double c1, c2;
      const double u   = ((double)j - g_half) * g_scale;
      const double raw = ModelEval(u, c1, c2);
      const double e   = (src[first + j] - g_yref) - raw;
      sse += e * e;
      g_pv[j]    = g_yref + raw;
      g_slope[j] = c1 * g_scale;
      g_curv[j]  = c2 * g_scale * g_scale;
   }
//--- degrees of freedom corrected residual scale
   const int dof = n - (g_level + 1);
   g_resid = (dof > 0 ? MathSqrt(sse / (double)dof) : MathSqrt(sse / (double)n));
   if(!MathIsValidNumber(g_resid) || g_resid < 0.0)
      return(false);
   g_band = g_mult * g_resid;
   return(true);
}

//+------------------------------------------------------------------+
//| Fit one candidate on a range; returns model coefficients         |
//+------------------------------------------------------------------+
bool FitCandidate(const double &src[], const int first, const int n,
                  const int skip_from, const int skip_to, const int level,
                  double &coef[]) {
   if(g_model == SOB_POLY)
      return(FitPoly(src, first, n, skip_from, skip_to, level, coef));
   return(FitSpline(src, first, n, skip_from, skip_to, level, coef));
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
double EvalCandidate(const double &coef[], const int level, const double u) {
   if(g_model == SOB_POLY) {
      double c1, c2;
      return(PolyEval(coef, level, u, c1, c2));
   }
//--- the spline basis is evaluated straight from the candidate coefficients
   return(SplineEvalArr(u, coef));
}

//+------------------------------------------------------------------+
//| Pick the winning degree / span count from the CV scores          |
//+------------------------------------------------------------------+
bool PickLevel(const double &cv_sse[], const double &cv_wgt[],
               const int level_max, int &out_level) {
   int    best = 0;
   double best_cv = 0.0;
   if(g_prev_level >= 1 && g_prev_level <= level_max && cv_wgt[g_prev_level] > 0.0) {
      best = g_prev_level;
      best_cv = cv_sse[g_prev_level] / cv_wgt[g_prev_level];
   }
   for(int lev = 1; lev <= level_max; lev++) {
      if(cv_wgt[lev] <= 0.0)
         continue;
      const double cv = cv_sse[lev] / cv_wgt[lev];
      if(best == 0 || cv < best_cv * (1.0 - SOB_CV_TOL)) {
         best = lev;
         best_cv = cv;
      }
   }
   if(best == 0)
      return(false);

   out_level = best;
   g_prev_level = best;
   g_cv_mse = best_cv;
   return(true);
}

//+------------------------------------------------------------------+
//| Polynomial CV: prefix moments are accumulated in one single pass |
//| over the window instead of refitting every prefix per candidate. |
//| Each checkpoint is a set of nested prefixes, so the normal        |
//| equations of all earlier training prefixes are reused.           |
//+------------------------------------------------------------------+
bool SelectLevelPoly(const double &src[], const int first, const int n,
                     const int level_max, int &out_level) {
   int folds = SOB_CV_FOLDS;
   while(folds > 2 && n / folds < level_max + 4)
      folds--;
   if(n / folds < level_max + 4)
      return(false);

   double cv_sse[SOB_MAX_DEGREE + 1];
   double cv_wgt[SOB_MAX_DEGREE + 1];
   for(int i = 0; i <= SOB_MAX_DEGREE; i++) {
      cv_sse[i] = 0.0;
      cv_wgt[i] = 0.0;
   }

//--- running moments of the prefix [0, j)
   double mom[2 * SOB_MAX_DEGREE + 1];
   double rhs[SOB_MAX_DEGREE + 1];
   ArrayInitialize(mom, 0.0);
   ArrayInitialize(rhs, 0.0);

   int next_cp = 1;
   for(int j = 0; j < n; j++) {
      const double u = ((double)j - g_half) * g_scale;
      const double y = src[first + j] - g_yref;
      if(!MathIsValidNumber(y))
         return(false);
      double pw = 1.0;
      for(int k = 0; k <= 2 * level_max; k++) {
         mom[k] += pw;
         pw *= u;
      }
      pw = 1.0;
      for(int k = 0; k <= level_max; k++) {
         rhs[k] += y * pw;
         pw *= u;
      }

      //--- a checkpoint gathered enough training bars: score every candidate
      while(next_cp < folds && (next_cp * n) / folds == j + 1) {
         const int t0  = j + 1;                        // trained on [0, t0)
         const int t1  = ((next_cp + 1) * n) / folds;  // scored on [t0, t1)
         const double wgt = (double)next_cp;           // recency weight
         if(t1 > t0) {
            for(int lev = 1; lev <= level_max; lev++) {
               const int m = lev + 1;
               double a[(SOB_MAX_DEGREE + 4) * (SOB_MAX_DEGREE + 4)];
               double b[SOB_MAX_DEGREE + 4];
               for(int r = 0; r < m; r++) {
                  for(int c = 0; c < m; c++)
                     a[r * m + c] = mom[r + c];
                  b[r] = rhs[r];
               }
               double coef[];
               if(!SolveDense(a, b, m, coef))
                  continue;
               double sse = 0.0;
               for(int k = t0; k < t1; k++) {
                  double c1, c2;
                  const double uu = ((double)k - g_half) * g_scale;
                  const double pv = PolyEval(coef, lev, uu, c1, c2);
                  const double e  = (src[first + k] - g_yref) - pv;
                  sse += e * e;
               }
               cv_sse[lev] += wgt * sse;
               cv_wgt[lev] += wgt * (double)(t1 - t0);
            }
         }
         next_cp++;
      }
   }

   return(PickLevel(cv_sse, cv_wgt, level_max, out_level));
}

//+------------------------------------------------------------------+
//| Degree / span selection by expanding-window validation           |
//+------------------------------------------------------------------+
bool SelectLevel(const double &src[], const int first, const int n,
                 const int level_max, int &out_level) {
//--- the polynomial path reuses prefix moments, the spline basis does not
   if(g_model == SOB_POLY)
      return(SelectLevelPoly(src, first, n, level_max, out_level));

   int folds = SOB_CV_FOLDS;
   while(folds > 2 && n / folds < level_max + 4)
      folds--;
   if(n / folds < level_max + 4)
      return(false);

   double cv_sse[SOB_MAX_DEGREE + 1];
   double cv_wgt[SOB_MAX_DEGREE + 1];
   for(int i = 0; i <= SOB_MAX_DEGREE; i++) {
      cv_sse[i] = 0.0;
      cv_wgt[i] = 0.0;
   }

   for(int j = 1; j < folds; j++) {
      const int t0 = (j * n) / folds;          // trained on [0, t0)
      const int t1 = ((j + 1) * n) / folds;    // scored on [t0, t1)
      if(t1 <= t0)
         continue;
      const double wgt = (double)j;            // recency weight

      for(int lev = 1; lev <= level_max; lev++) {
         double coef[];
         if(!FitCandidate(src, first, n, t0, n, lev, coef))
            continue;
         double sse = 0.0;
         for(int k = t0; k < t1; k++) {
            const double u  = ((double)k - g_half) * g_scale;
            const double pv = EvalCandidate(coef, lev, u);
            const double e  = (src[first + k] - g_yref) - pv;
            sse += e * e;
         }
         cv_sse[lev] += wgt * sse;
         cv_wgt[lev] += wgt * (double)(t1 - t0);
      }
   }

   return(PickLevel(cv_sse, cv_wgt, level_max, out_level));
}

//+------------------------------------------------------------------+
//| Fit the window: reference level, degree (spans), model           |
//+------------------------------------------------------------------+
bool FitWindow(const double &src[], const int first, const int n) {
   if(first < 0 || n < 6 || first + n > ArraySize(src))
      return(false);

   int level_max = g_max_degree;
   if(g_model == SOB_POLY) {
      level_max = IMin(level_max, n - 4);
   } else {
      level_max = IMin(level_max, n / 8);
   }
   if(level_max < 1)
      level_max = 1;

//--- a validation block must leave enough points for the top candidate
   if(g_auto_degree)
      while(level_max > 1 && n - (n + 1) / 2 < level_max + 4)
         level_max--;

//--- reference level and geometry
   double sum = 0.0;
   for(int j = 0; j < n; j++) {
      const double v = src[first + j];
      if(!MathIsValidNumber(v))
         return(false);
      sum += v;
   }
   g_yref = sum / (double)n;
   g_half = (double)(n - 1) / 2.0;
   if(g_half < 0.5)
      g_half = 0.5;
   g_scale = 1.0 / g_half;

//--- degree / span count
   int level = level_max;
   g_cv_mse = 0.0;
   if(g_auto_degree) {
      if(!SelectLevel(src, first, n, level_max, level))
         return(false);
   } else {
      level = IMin(IMax(g_max_degree, 1), level_max);
   }

//--- final fit over the whole window
   if(!FitCandidate(src, first, n, 0, 0, level, g_coef))
      return(false);
   g_level = level;
   if(g_model == SOB_SPLINE)
      BuildKnots(level);          // restore the knot vector of the selected span count

//--- one evaluation pass: cached values, band scale
   return(EvaluateWindow(src, first, n));
}

//+------------------------------------------------------------------+
//| Bar storage                                                      |
//+------------------------------------------------------------------+
void StoreBar(const int i, const double bar_close, const double value, const double slope) {
   const double upper = value + g_band;
   const double lower = value - g_band;
   const double eps   = SOB_FLAT_BAND * g_band / (double)IMax(g_period, 1);

   int trend = 2;
   if(slope > eps)
      trend = 0;
   else if(slope < -eps)
      trend = 1;

   mBuf[i] = value;
   mCol[i] = (double)trend;
   uBuf[i] = upper;
   lBuf[i] = lower;
   uCol[i] = (double)((bar_close > upper) ? 3 : trend);
   lCol[i] = (double)((bar_close < lower) ? 3 : trend);

   slopeBuf[i] = slope;
   curvBuf[i]  = 0.0;               // filled by the caller when available
   levelBuf[i] = (double)g_level;
   scaleBuf[i] = g_resid;
   bandBuf[i]  = g_band;
}

//+------------------------------------------------------------------+
//| Bulk clear: everything outside the anchored window is not drawn  |
//+------------------------------------------------------------------+
void ClearRange(const int from, const int to) {
   if(from < 0 || to <= from)
      return;
   const int cnt = to - from;
   ArrayFill(mBuf, from, cnt, EMPTY_VALUE);
   ArrayFill(uBuf, from, cnt, EMPTY_VALUE);
   ArrayFill(lBuf, from, cnt, EMPTY_VALUE);
   ArrayFill(slopeBuf, from, cnt, EMPTY_VALUE);
   ArrayFill(curvBuf, from, cnt, EMPTY_VALUE);
   ArrayFill(levelBuf, from, cnt, EMPTY_VALUE);
   ArrayFill(scaleBuf, from, cnt, EMPTY_VALUE);
   ArrayFill(bandBuf, from, cnt, EMPTY_VALUE);
   ArrayFill(mCol, from, cnt, 0.0);
   ArrayFill(uCol, from, cnt, 0.0);
   ArrayFill(lCol, from, cnt, 0.0);
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void ResetBuffers() {
   ArrayInitialize(mBuf, EMPTY_VALUE);
   ArrayInitialize(uBuf, EMPTY_VALUE);
   ArrayInitialize(lBuf, EMPTY_VALUE);
   ArrayInitialize(slopeBuf, EMPTY_VALUE);
   ArrayInitialize(curvBuf, EMPTY_VALUE);
   ArrayInitialize(levelBuf, EMPTY_VALUE);
   ArrayInitialize(scaleBuf, EMPTY_VALUE);
   ArrayInitialize(bandBuf, EMPTY_VALUE);
   ArrayInitialize(mCol, 0.0);
   ArrayInitialize(uCol, 0.0);
   ArrayInitialize(lCol, 0.0);
   g_prev_level = 0;
   g_paint_first = -1;
   g_paint_to    = -1;
}

//+------------------------------------------------------------------+
//| On-chart info panel                                              |
//+------------------------------------------------------------------+
void InfoSet(const int line, const string text) {
   if(!g_show_info)
      return;
   const string name = g_obj_prefix + IntegerToString(line);
   if(ObjectFind(0, name) < 0) {
      if(!ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0))
         return;
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 8);
      ObjectSetString(0, name, OBJPROP_FONT, "Consolas");
   }
   ObjectSetInteger(0, name, OBJPROP_CORNER, g_info_corner);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, g_info_x);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, g_info_anchor);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, g_info_y + SOB_INFO_LINE_H * line);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clrSilver);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void InfoClear() {
   for(int i = 0; i < SOB_INFO_LINES; i++) {
      const string name = g_obj_prefix + IntegerToString(i);
      if(ObjectFind(0, name) >= 0)
         ObjectDelete(0, name);
   }
}

//+------------------------------------------------------------------+
//| Initialisation                                                   |
//+------------------------------------------------------------------+
int OnInit() {
   g_model        = InpModel;
   g_period       = IMax(InpPeriod, 10);
   g_max_degree   = IMin(IMax(InpMaxDegree, 1), SOB_MAX_DEGREE);
   g_auto_degree  = InpAutoDegree;
   g_mult         = (InpBandMult > 0.0 ? InpBandMult : 0.0);

   g_use_dyn      = InpUseDynamicPeriod;

   if(InpPeriod != g_period)
      PrintFormat("%s: InpPeriod=%d clamped to %d.", "SelfOptimizerBands", InpPeriod, g_period);
   if(InpMaxDegree != g_max_degree)
      PrintFormat("SelfOptimizerBands: InpMaxDegree=%d clamped to %d.", InpMaxDegree, g_max_degree);
   if(InpBandMult != g_mult)
      PrintFormat("SelfOptimizerBands: InpBandMult=%.3f is negative, using %.3f.", InpBandMult, g_mult);

   const int min_period = g_max_degree + 6;
   g_min_period = min_period;   // also the lower bound of the dynamic window
   if(g_period < min_period) {
      g_period = min_period;
      PrintFormat("SelfOptimizerBands: window raised to %d bars for %d degree/spans.",
                  g_period, g_max_degree);
   }

//--- the user window in bars, kept stable while the dynamic one moves
   g_base_period = g_period;

//--- a window longer than one day cannot be modelled: use it as-is
   if(g_use_dyn && !DynApplicable())
      g_use_dyn = false;

//--- dynamic fit window: replaces the fixed window when enabled
   if(g_use_dyn) {
      g_dyn_target = DynTargetMinutes();
      if(!g_dyn.Init(_Symbol, g_dyn_target, SOB_DYN_DAYS, SOB_DYN_LOCATION)) {
         Print("SelfOptimizerBands: CDynamicPeriod::Init() failed - M1/D1 history is not ready. "
               "Falling back to the fixed window InpPeriod.");
         g_use_dyn = false;
      } else {
         const int eff = g_dyn.GetEffectivePeriod();
         g_period = DynWindowBars(eff, g_dyn_target);
         PrintFormat("SelfOptimizerBands: dynamic window %d bars -> target %d min, "
                     "effective %d min -> %d bars (profile %d days).",
                     g_base_period, g_dyn_target, eff, g_period, SOB_DYN_DAYS);
      }
   }


//--- buffers
   SetIndexBuffer(0, mBuf, INDICATOR_DATA);
   SetIndexBuffer(1, mCol, INDICATOR_COLOR_INDEX);
   SetIndexBuffer(2, uBuf, INDICATOR_DATA);
   SetIndexBuffer(3, uCol, INDICATOR_COLOR_INDEX);
   SetIndexBuffer(4, lBuf, INDICATOR_DATA);
   SetIndexBuffer(5, lCol, INDICATOR_COLOR_INDEX);
   SetIndexBuffer(6, slopeBuf, INDICATOR_CALCULATIONS);
   SetIndexBuffer(7, curvBuf, INDICATOR_CALCULATIONS);
   SetIndexBuffer(8, levelBuf, INDICATOR_CALCULATIONS);
   SetIndexBuffer(9, scaleBuf, INDICATOR_CALCULATIONS);
   SetIndexBuffer(10, bandBuf, INDICATOR_CALCULATIONS);

//--- plots
   g_short_name = StringFormat("SOB(%d)", g_period);
   IndicatorSetString(INDICATOR_SHORTNAME, g_short_name);
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);

   for(int p = 0; p < 3; p++) {
      PlotIndexSetDouble(p, PLOT_EMPTY_VALUE, EMPTY_VALUE);
      PlotIndexSetInteger(p, PLOT_SHIFT, 0);
   }

   PlotIndexSetString(0, PLOT_LABEL, g_short_name + " middle");
   PlotIndexSetString(1, PLOT_LABEL, g_short_name + " upper");
   PlotIndexSetString(2, PLOT_LABEL, g_short_name + " lower");

//--- info panel: a negative coordinate anchors to the right / bottom edge
   g_show_info  = InpShowInfo;
   g_info_x     = (InpInfoX < 0 ? -InpInfoX : InpInfoX);
   g_info_y     = (InpInfoY < 0 ? -InpInfoY : InpInfoY);
   if(InpInfoX < 0 && InpInfoY < 0)
      g_info_corner = CORNER_RIGHT_LOWER;
   else if(InpInfoX < 0)
      g_info_corner = CORNER_RIGHT_UPPER;
   else if(InpInfoY < 0)
      g_info_corner = CORNER_LEFT_LOWER;
   else
      g_info_corner = CORNER_LEFT_UPPER;
   switch(g_info_corner) {
      case CORNER_RIGHT_UPPER: g_info_anchor = ANCHOR_RIGHT_UPPER; break;
      case CORNER_LEFT_LOWER:  g_info_anchor = ANCHOR_LEFT_LOWER;  break;
      case CORNER_RIGHT_LOWER: g_info_anchor = ANCHOR_RIGHT_LOWER; break;
      default:                 g_info_anchor = ANCHOR_LEFT_UPPER;
   }

//--- object prefix must stay unique per instance and symbol/timeframe
   g_obj_prefix = StringFormat("SOB_%d_%s_%d_", ChartID(), _Symbol, g_period);
   InfoClear();
   g_last_rates = -1;

   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Deinitialisation                                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason) {
   InfoClear();
   Comment("");
}

//+------------------------------------------------------------------+
//| Iteration                                                        |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const int begin,
                const double &price[]) {
   if(rates_total <= 0 || ArraySize(price) < rates_total)
      return(0);

   int pc = prev_calculated;
   if(pc > rates_total)
      pc = 0;

   if(pc <= 0)
      ResetBuffers();

//--- new candles only: nothing to do while the series length is unchanged
   if(pc > 0 && rates_total == g_last_rates)
      return(rates_total);

//--- dynamic window: refresh the activity profile, follow the effective period
   if(g_use_dyn) {
      g_dyn.Update();
      const int dyn_period = DynWindowBars(g_dyn.GetEffectivePeriod(), g_dyn_target);
      if(dyn_period != g_period) {
         g_period      = dyn_period;
         g_short_name  = StringFormat("SOB(%d)", g_period);
         IndicatorSetString(INDICATOR_SHORTNAME, g_short_name);
      }
   }

//--- anchored fit: the whole window is painted from the newest closed bar
   const int anchor = rates_total - 2;        // last closed bar
   const int first  = anchor - g_period + 1;

   if(first < 0) {
      InfoSet(0, StringFormat("%s waiting for history: %d / %d bars",
                              g_short_name, rates_total, g_period + 1));
      for(int i = 1; i < SOB_INFO_LINES; i++)
         InfoSet(i, "");
      g_last_rates = rates_total;
      return(0);
   }

//--- blank only the bars that were painted last time and are now older
//--- than the window; the rest of the history is already empty
   if(g_paint_first >= 0 && g_paint_first < first) {
      const int old_to = IMin(g_paint_to + 1, first);
      ClearRange(g_paint_first, old_to);
   }

   if(FitWindow(price, first, g_period)) {
      for(int i = first; i <= anchor; i++) {
         const int j = i - first;
         StoreBar(i, price[i], g_pv[j], g_slope[j]);
         curvBuf[i] = g_curv[j];
      }
   }
//--- the forming bar is never drawn
   ClearRange(anchor + 1, rates_total);

//--- info panel
   if(g_show_info) {
      const double close_px = price[anchor];
      const double half = (bandBuf[anchor] != EMPTY_VALUE ? bandBuf[anchor] : 0.0);
      const double z = (half > 0.0 ? (close_px - mBuf[anchor]) / half : 0.0);
      InfoSet(0, StringFormat("%s  %s %s  %s", g_short_name, _Symbol,
                              EnumToString(_Period),
                              (g_model == SOB_POLY ? "poly" : "spline")));
      InfoSet(1, StringFormat("window %d  %s %d  cv %.5g",
                              g_period,
                              (g_model == SOB_POLY ? "deg" : "span"),
                              g_level,
                              (g_auto_degree ? MathSqrt(DMax(g_cv_mse, 0.0)) : 0.0)));
      InfoSet(2, StringFormat("resid %.5g  band %.5g  z %+.2f", g_resid, half, z));
      InfoSet(3, StringFormat("slope %.5g  curv %.5g",
                              slopeBuf[anchor] == EMPTY_VALUE ? 0.0 : slopeBuf[anchor],
                              curvBuf[anchor] == EMPTY_VALUE ? 0.0 : curvBuf[anchor]));
   }

//--- remember what was painted so the next pass blanks only the bars
//--- that fell out of the window
   g_paint_first = first;
   g_paint_to    = rates_total - 1;

   g_last_rates = rates_total;
   return(rates_total);
}
//+------------------------------------------------------------------+
/*
**Version 6.03 — updated calculation core**

• Bug fixes: band colours, cleared history outside the window, 
  complexity selection, input validation.
• New model: cubic B-spline alongside the polynomial.
• New option: Dynamic Period (activity-based window, intraday).
• Faster: single-pass validation, no external library, one fit per candle.

extrapolate bars removed

Inputs were renamed and templates from the previous version do not load —
please re-apply your settings once. The window repaints on each new candle,
as before; the forming bar is never used.
*/
//+------------------------------------------------------------------+
//| Self-optimising regression bands, export edition.                |
//|                                                                  |
//| This is the trimmed distribution build of SelfOptimizerBands:    |
//| only the features that make the indicator usable out of the box  |
//| are left, everything else is fixed to a sensible default.        |
//| Single-file build: the dynamic period class is inlined below.    |
//|                                                                  |
//| LICENSE                                                          |
//|   Original work of the author. All rights reserved. No 3rd-party |
//|   code is included: the dynamic period class is inlined from the |
//|   author's own DynamicPeriod.mqh, which is not redistributed.    |
//|   Regression core, B-spline model, validation and plotting code  |
//|   were written for this indicator.                               |
//|                                                                  |
//| MODEL                                                            |
//|   Least-squares fit of the applied price over the last InpPeriod |
//|   bars, in normalised coordinates u = [-1 .. +1]:                |
//|     SOB_POLY   - polynomial, degree 1..InpMaxDegree              |
//|     SOB_SPLINE - cubic B-spline, clamped uniform knots,          |
//|                  1..InpMaxDegree spans (segments). A spline is   |
//|                  local, so it follows regime changes without the |
//|                  global ringing a high-order polynomial shows.   |
//|                  A spline lives only inside its knot domain.     |
//|                                                                  |
//| DYNAMIC FIT WINDOW                                               |
//|   InpUseDynamicPeriod keeps the window in bars but sizes it from |
//|   the current activity: the requested bar count is converted to  |
//|   minutes and handed to the inlined CDynamicPeriod model, whose  |
//|   effective period is mapped back to bars by density ratio.      |
//|   That model only covers one day of clock time (1440 minutes): a |
//|   window that spans more than a day is used as-is: the model is  |
//|   skipped and the fit stays anchored to the requested bars.      |
//|   The activity profile uses the fixed internal values below.     |
//|                                                                  |
//| DEGREE / SEGMENT SELECTION                                       |
//|   Expanding-window walk-forward validation over a fixed number   |
//|   of blocks. When InpAutoDegree is false the fit always uses      |
//|   InpMaxDegree (clamped to what the window can support).         |
//|                                                                  |
//| CALCULATION                                                      |
//|   Single anchored fit: one regression is fitted on the last      |
//|   InpPeriod closed bars and painted over the whole window, so    |
//|   the bands describe the current window (the legacy hindsight    |
//|   view). The forming bar is never used. Because the anchor        |
//|   advances with every new candle, the already painted bars are   |
//|   refitted on each new candle and therefore repaint.             |
//|   The indicator recalculates on new candles only, never on       |
//|   every tick.                                                    |
//|                                                                  |
//|   Bars older than the window are left as EMPTY_VALUE: the        |
//|   history before the anchored window is not drawn at all and     |
//|   it never influences the fit.                                   |
//|                                                                  |
//| BANDS                                                            |
//|   Half width = InpBandMult * (residual RMS of the fit, corrected |
//|   for the number of model parameters).                           |
//|                                                                  |
//| iCustom CONTRACT (buffer order, INDICATOR_DATA unless noted)     |
//|    0 middle value            1 middle colour index (CALCULATIONS)|
//|    2 upper band              3 upper colour index                |
//|    4 lower band              5 lower colour index                |
//|    6 slope, price per bar    7 curvature, price per bar^2        |
//|    8 complexity used (degree, or span count for the spline)      |
//|    9 residual scale (price units)  10 band half width            |
//|    6..10 are INDICATOR_CALCULATIONS. Empty points are            |
//|   EMPTY_VALUE.                                                   |
//|   Colour map: 0 = rising, 1 = falling, 2 = flat,                 |
//|               3 = bar closed outside the band (bands only).      |
//|                                                                  |
//| VERSION HISTORY                                                  |
//|   6.03  2026.12.27   over-day windows bypass the model           |
//|     - A requested window that spans more than 1440 minutes is    |
//|       used as-is: CDynamicPeriod is skipped silently instead of  |
//|       being fed a clamped target.                                |
//|   6.02  2026.12.27   window in bars, minute plumbing fixed       |
//|     - InpPeriod is now always a bar count. In dynamic mode it is |
//|       converted to a minute target for CDynamicPeriod (clamped to|
//|       one day, SOB_DYN_MAX_MIN) and the answer is mapped back to |
//|       bars by density ratio; high timeframes no longer collapse  |
//|       the window to the minimum.                                 |
//|   6.01  2026.12.27   single-file build, projection removed       |
//|     - CDynamicPeriod is inlined, so the source has no #include   |
//|       dependency and compiles on its own.                        |
//|     - Projection removed: InpProjection and the three projected  |
//|       buffers and plots are gone. 14 buffers / 6 plots became    |
//|       11 / 3 and the iCustom calculations moved from 9..13 to    |
//|       6..10.                                                     |
//|     - The bands describe the anchored window only; there is no    |
//|       forecast cone and no PLOT_SHIFT on any plot.               |
//|   6.00  replaces the MQL5 Market release v4.04                   |
//|     - Fixed: colour-index buffers, ghost trail of old bars, plot |
//|       shift from the projection, tie-break in complexity choice, |
//|       missing input validation, stale #property version.         |
//|     - New: cubic B-spline model, dynamic period, auto degree by  |
//|       walk-forward validation, four colour states, info panel.   |
//|     - Faster: one moment pass instead of a refit per degree, no   |
//|       Alglib dependency, no redraw from the calculation path.    |
//|   4.04  last MQL5 Market release of the previous series.         |
//|                                                                  |
//| Note: a regression describes past prices. It is a model of the   |
//| window, not a forecast, and carries no guarantee of profit.      |
//+------------------------------------------------------------------+
