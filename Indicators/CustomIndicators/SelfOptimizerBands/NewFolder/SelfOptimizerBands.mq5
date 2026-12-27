//+------------------------------------------------------------------+
//|                                           SelfOptimizerBands.mq5 |
//|                                      Copyright 2025, Mehdi Safar |
//|                         https://www.mql5.com/en/users/lzurawski1 |
//+------------------------------------------------------------------+
//| Self-optimising regression bands, version 5.30.                  |
//|                                                                  |
//| MODEL                                                            |
//|   Least-squares fit of the applied price over the last N bars,   |
//|   in normalised coordinates u = [-1 .. +1] (centred/scaled, which |
//|   keeps the normal equations well conditioned):                  |
//|     SOB_POLY   - polynomial, degree 1..InpMaxDegree              |
//|     SOB_SPLINE - cubic B-spline, clamped uniform knots,          |
//|                  1..InpMaxDegree spans (segments). A spline is   |
//|                  local, so it follows regime changes without the |
//|                  global ringing a high-order polynomial shows.   |
//|                  A spline is only defined inside its knot domain, |
//|                  therefore the projection is disabled for it.    |
//|   Optional exponentially decayed WLS (InpHalfLife > 0) gives the |
//|   newest bars more influence, which is the standard cure for a   |
//|   regression that lags a regime change.                          |
//|                                                                  |
//| DYNAMIC FIT WINDOW                                               |
//|   InpUseDynamicPeriod replaces the fixed InpPeriod by the        |
//|   effective period of CDynamicPeriod (Include/DynamicPeriod.mqh).|
//|   That window is measured in traded activity: the class keeps a  |
//|   minute-of-day tick-volume profile from InpDynDayPeriod D1 days |
//|   plus the live session, and returns the number of minutes whose |
//|   expected volume equals InpDynTargetPeriod minutes of average    |
//|   activity. Minutes are converted to chart bars, so the window   |
//|   covers a roughly constant amount of activity instead of a      |
//|   constant number of bars. Because the window moves, bars that   |
//|   are already published are not refitted in SOB_ROLLING; only    |
//|   the newest bar uses the current window. The class needs M1 and |
//|   D1 history of the chart symbol.                                |
//|                                                                  |
//| DEGREE / SEGMENT SELECTION                                       |
//|   Expanding-window walk-forward validation. The window is cut in |
//|   InpCVFolds contiguous chronological blocks; checkpoint j trains |
//|   on the prefix [0, t_j) and scores the very next block, so every |
//|   candidate is judged on bars it has not seen. Later checkpoints  |
//|   weigh more (recency weighting). The winner must beat the        |
//|   incumbent (previous bar's choice) by SOB_CV_TOL, which damps    |
//|   bar-to-bar flapping. The final model is refitted on the whole   |
//|   window with the selected complexity.                           |
//|                                                                  |
//| CALCULATION MODES                                                |
//|   SOB_ROLLING - one fit per bar using only past bars; closed-bar  |
//|                 values never change (non-repainting, default).    |
//|   SOB_LIVE    - like rolling, but the forming bar is refitted     |
//|                 every InpLiveThrottleMs milliseconds. The last    |
//|                 bar repaints until it closes.                     |
//|   SOB_ANCHOR  - one fit anchored at the newest bar, painted over  |
//|                 the whole window (legacy v4 behaviour, hindsight, |
//|                 repaints).                                        |
//|                                                                  |
//| BANDS                                                            |
//|   Half width = InpBandMult * scale, scale chosen by InpBandMode:  |
//|     RMS / MAD      - residual scale of the fit (standard/robust)  |
//|     Q68 / Q95      - empirical quantile of |residual|             |
//|     MOVE           - mean absolute bar-to-bar change of the       |
//|                      applied price over InpAtrPeriod bars (a True |
//|                      Range free volatility proxy, because the     |
//|                      indicator works on the applied price series) |
//|   Optional DRAW_FILLING channel, trend/breakout colour map, an    |
//|   optional widening ("fan") projection and breakout arrows.       |
//|                                                                  |
//| iCustom CONTRACT (buffer order, INDICATOR_DATA unless noted)      |
//|    0 middle value            1 middle colour index (CALCULATIONS) |
//|    2 upper band              3 upper colour index                 |
//|    4 lower band              5 lower colour index                 |
//|    6 / 7 channel fill copies 8 projected middle                   |
//|    9 projected upper        10 projected lower                    |
//|   11 arrow up               12 arrow down                         |
//|   13 slope, price per bar   14 curvature, price per bar^2         |
//|   15 complexity used (degree, or span count for the spline)       |
//|   16 residual scale (price units)   17 band half width            |
//|   13..17 are INDICATOR_CALCULATIONS. Empty points are EMPTY_VALUE. |
//|   Colour map: 0 = rising, 1 = falling, 2 = flat,                  |
//|               3 = bar closed outside the band (bands only).       |
//|   Projection plots carry PLOT_SHIFT = InpProjection and only their |
//|   stored values are moved; the historical plots are bar aligned.  |
//|   Historical values are refitted only in SOB_ANCHOR mode; in      |
//|   SOB_ROLLING they are frozen once the bar closes.                |
//|                                                                  |
//| Note: a regression describes past prices. It is a model of the    |
//| window, not a forecast, and carries no guarantee of profit.       |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, Mehdi Safar"
#property link      "https://www.mql5.com/en/users/lzurawski1"
#property version   "5.30"
#property description "Self-optimising polynomial/B-spline regression bands."
#property description "Complexity chosen by walk-forward validation; optional decayed WLS weighting."
#property description "Rolling mode is non-repainting, LIVE refreshes the forming bar, ANCHOR is the legacy hindsight fit."

#property indicator_chart_window
#property indicator_buffers 18
#property indicator_plots   9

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
//--- 4 channel fill
#property indicator_label4  "SOB channel"
#property indicator_type4   DRAW_FILLING
#property indicator_color4  clrTeal,clrMaroon
//--- 5..7 projection
#property indicator_label5  "SOB projected middle"
#property indicator_type5   DRAW_LINE
#property indicator_color5  clrDodgerBlue
#property indicator_style5  STYLE_SOLID
#property indicator_width5  1
#property indicator_label6  "SOB projected upper"
#property indicator_type6   DRAW_LINE
#property indicator_color6  clrDodgerBlue
#property indicator_style6  STYLE_DOT
#property indicator_width6  1
#property indicator_label7  "SOB projected lower"
#property indicator_type7   DRAW_LINE
#property indicator_color7  clrDodgerBlue
#property indicator_style7  STYLE_DOT
#property indicator_width7  1
//--- 8..9 breakout arrows
#property indicator_label8  "SOB breakout up"
#property indicator_type8   DRAW_ARROW
#property indicator_color8  clrDodgerBlue
#property indicator_width8  1
#property indicator_label9  "SOB breakout down"
#property indicator_type9   DRAW_ARROW
#property indicator_color9  clrOrangeRed
#property indicator_width9  1

//--- optional activity based fit window
#include <DynamicPeriod.mqh>

//+------------------------------------------------------------------+
//| Enumerations                                                     |
//+------------------------------------------------------------------+
enum ENUM_SOB_MODEL {
   SOB_POLY   = 0,   // Polynomial
   SOB_SPLINE = 1    // Cubic B-spline (no projection)
};

enum ENUM_SOB_CALC_MODE {
   SOB_ROLLING = 0,  // Rolling per bar (non-repainting)
   SOB_LIVE    = 1,  // Rolling + throttled refresh of the forming bar
   SOB_ANCHOR  = 2   // Single fit at the newest bar (legacy, repaints)
};

enum ENUM_SOB_BAND_MODE {
   SOB_BAND_RMS  = 0,   // Residual RMS x multiplier
   SOB_BAND_MAD  = 1,   // Robust MAD x multiplier
   SOB_BAND_Q68  = 2,   // Empirical 68% quantile of |residual|
   SOB_BAND_Q95  = 3,   // Empirical 95% quantile of |residual|
   SOB_BAND_MOVE = 4    // Mean absolute bar move x multiplier
};

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+
input group "Model"
input ENUM_SOB_MODEL     InpModel        = SOB_POLY;   // Fit model
input int                InpPeriod       = 240;        // Fit window in bars
input int                InpMaxDegree    = 5;          // Max degree (poly) / max spans (spline), 1..8
input bool               InpAutoDegree   = true;       // Walk-forward selection of degree/spans
input int                InpFixedDegree  = 2;          // Degree/spans when auto-select is off
input int                InpCVFolds      = 4;          // Validation blocks (2..10)
input double             InpHalfLife     = 0.0;        // WLS half-life in bars (0 = unweighted)

input group "Dynamic window"
input bool               InpUseDynamicPeriod = false;  // Use the CDynamicPeriod window instead of InpPeriod
input int                InpDynTargetPeriod  = 240;    // Dynamic window target, minutes of average activity
input int                InpDynDayPeriod     = 10;     // Days of tick-volume profile for the dynamic window
input double             InpDynLocation      = 0.0;    // Dynamic window candle location, -100..+100

input group "Bands"
input ENUM_SOB_BAND_MODE InpBandMode     = SOB_BAND_RMS; // Band width estimator
input double             InpBandMult     = 2.0;        // Band half width multiplier
input int                InpAtrPeriod    = 14;         // Lookback for SOB_BAND_MOVE
input bool               InpFillBands    = true;       // Fill the channel between the bands

input group "Projection"
input int                InpProjection   = 15;         // Bars projected ahead (0 = off, poly only)
input bool               InpFanProjection= true;       // Widen the projection with the horizon

input group "Calculation"
input ENUM_SOB_CALC_MODE InpCalcMode     = SOB_ROLLING; // Calculation model
input bool               InpClosedBarsOnly = true;     // Ignore the forming bar (rolling)
input int                InpMaxBars      = 5000;       // Max bars to calculate (0 = all)
input int                InpLiveThrottle = 250;        // LIVE refresh interval, ms

input group "Signals"
input bool               InpShowSignals  = true;       // Draw breakout arrows
input bool               InpAlertPopup   = false;      // Alert() on breakout / slope flip / squeeze
input bool               InpAlertPush    = false;      // SendNotification() on the same events

input group "Display"
input bool               InpShowInfo     = true;       // On-chart info panel
input color              InpInfoColor    = clrSilver;  // Info panel text colour

//+------------------------------------------------------------------+
//| Constants and state                                              |
//+------------------------------------------------------------------+
#define SOB_MAX_DEGREE 8        // hard limit for degree / span count
#define SOB_FLAT_BAND  0.25     // drift below this share of the band over the window = flat
#define SOB_PIVOT_EPS  1e-12    // pivot threshold for the dense solver
#define SOB_CV_TOL     0.002    // relative validation gain required to change complexity
#define SOB_SQZ_RATIO  0.70     // band-width squeeze threshold vs recent average
#define SOB_LN2        0.6931471805599453
#define SOB_INFO_LINES 5

//--- indicator buffers
double mBuf[], mCol[];        // 0,1
double uBuf[], uCol[];        // 2,3
double lBuf[], lCol[];        // 4,5
double fUp[], fLo[];          // 6,7 channel fill copies
double pMidBuf[], pUpBuf[], pLoBuf[];          // 8,9,10
double arrUp[], arrDn[];      // 11,12
double slopeBuf[], curvBuf[], levelBuf[], scaleBuf[], bandBuf[];   // 13..17

//--- model state (valid after a successful FitWindow)
double g_coef[];              // model coefficients
double g_knot[];              // spline knot vector
int    g_nknot  = 0;
int    g_ncoef  = 0;
int    g_knot_spans = -1;    // span count the current knot vector belongs to
int    g_level  = 1;          // degree or span count
double g_yref   = 0.0;
double g_half   = 1.0;        // half width of the window in bars
double g_scale  = 1.0;        // 1 / g_half : du per bar
double g_band   = 0.0;        // band half width in price units
double g_resid  = 0.0;        // residual scale in price units
double g_cv_mse = 0.0;        // held-out MSE of the chosen complexity
int    g_prev_level = 0;      // previous bar's complexity (hysteresis)
double g_w[];                 // WLS weights of the current window
double g_mom[2 * SOB_MAX_DEGREE + 1];
double g_rhs[SOB_MAX_DEGREE + 1];
double g_res[];               // residual scratch
double g_basis[SOB_MAX_DEGREE + 4];   // re-used by the spline builder

//--- per-window evaluation cache (capacity grows to the largest window)
double g_pv[];                // model value per window bar
double g_slope[];             // slope per window bar
double g_curv[];              // curvature per window bar
bool   g_cache_ok = false;    // cache is valid for the current window

//--- validated inputs
ENUM_SOB_MODEL      g_model        = SOB_POLY;
int                 g_period       = 240;
int                 g_max_degree   = 5;
bool                g_auto_degree  = true;
int                 g_fixed_degree = 2;
int                 g_folds        = 4;
double              g_half_life    = 0.0;
ENUM_SOB_BAND_MODE  g_band_mode    = SOB_BAND_RMS;
double              g_mult         = 2.0;
int                 g_move_period  = 14;
bool                g_fill         = true;
int                 g_projection   = 15;
bool                g_fan          = true;
ENUM_SOB_CALC_MODE  g_mode         = SOB_ROLLING;
bool                g_closed_only  = true;
int                 g_max_bars     = 5000;
int                 g_live_ms      = 250;
bool                g_show_signals = true;
bool                g_alert_popup  = false;
bool                g_alert_push   = false;
bool                g_show_info    = true;
color               g_info_color   = clrSilver;
string              g_short_name   = "SOB";
string              g_obj_prefix   = "SOB_INFO_";

//--- runtime guards
uint g_last_calc_ms = 0;
int  g_last_rates   = -1;
int  g_last_alert_bar = -1;

//--- dynamic fit window (Include/DynamicPeriod.mqh)
CDynamicPeriod g_dyn;
bool   g_use_dyn      = false;   // validated InpUseDynamicPeriod
int    g_dyn_target   = 240;     // validated InpDynTargetPeriod, minutes
int    g_dyn_days     = 10;      // validated InpDynDayPeriod
double g_dyn_location = 0.0;     // validated InpDynLocation
int    g_min_period   = 10;      // lower bound for the fit window, bars
bool   g_dyn_changed  = false;   // the effective window moved since the last pass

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
double DMin(const double a, const double b) {
   return(a < b ? a : b);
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
//--- convert a window expressed in minutes into chart bars, clamped
int DynBarsFromMinutes(const int minutes) {
   const int sec = PeriodSeconds(_Period);
   if(sec <= 0 || minutes <= 0)
      return(g_period);
   int bars = (int)MathRound((double)minutes * 60.0 / (double)sec);
   if(bars < g_min_period)
      bars = g_min_period;
   if(bars > 20000)
      bars = 20000;
   return(bars);
}

//--- current effective fit window, in bars, from the dynamic period model
int DynWindowBars() {
   return(DynBarsFromMinutes(g_dyn.GetEffectivePeriod()));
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

//--- WLS weight of window position j (0 = oldest, n-1 = newest)
double SelWeight(const int j, const int n) {
   if(g_half_life <= 0.0)
      return(1.0);
   return(MathExp(SOB_LN2 * ((double)j - (double)(n - 1)) / g_half_life));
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
      const double w = g_w[j];
      double pw = 1.0;
      for(int k = 0; k <= 2 * powers; k++) {
         g_mom[k] += w * pw;
         pw *= u;
      }
      pw = 1.0;
      for(int k = 0; k <= powers; k++) {
         g_rhs[k] += w * y * pw;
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
      const double w = g_w[j];
      const int span = FindSpan(u);
      BasisFuns(u, span, N);
      for(int r = 0; r < 4; r++) {
         const int i = span - 3 + r;
         if(i < 0 || i >= m)
            continue;
         b[i] += w * y * N[r];
         for(int c = 0; c < 4; c++) {
            const int k = span - 3 + c;
            if(k < 0 || k >= m)
               continue;
            a[i * m + k] += w * N[r] * N[c];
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
//| reused; no allocation happens in the steady state.               |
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
//| Residual / volatility scale of the current fit                   |
//+------------------------------------------------------------------+
double ComputeScale(const double &src[], const int first, const int n) {
   g_cache_ok = false;
//--- mean absolute bar move: True Range free volatility proxy
   if(g_band_mode == SOB_BAND_MOVE) {
      const int p = IMax(g_move_period, 2);
      int cnt = 0;
      double sum = 0.0;
      for(int k = 0; k < p; k++) {
         const int i = first + n - 1 - k;
         if(i - 1 < 0 || i >= ArraySize(src))
            break;
         sum += MathAbs(src[i] - src[i - 1]);
         cnt++;
      }
      return(cnt > 0 ? sum / (double)cnt : 0.0);
   }

//--- residuals of the fit; the same pass fills the bar cache used by
//--- the anchored paint loop so the model is not evaluated twice
   ArrayResize(g_res, n);
   g_cache_ok = (g_mode == SOB_ANCHOR && EnsureCache(n));
   double sse = 0.0;
   double wsum = 0.0;
   for(int j = 0; j < n; j++) {
      double c1, c2;
      const double u  = ((double)j - g_half) * g_scale;
      const double pv = ModelEval(u, c1, c2);
      const double e  = (src[first + j] - g_yref) - pv;
      g_res[j]   = MathAbs(e);
      if(g_cache_ok) {                 // only the ANCHOR paint pass reads this
         g_pv[j]    = g_yref + pv;
         g_slope[j] = c1 * g_scale;
         g_curv[j]  = c2 * g_scale * g_scale;
      }
      sse  += g_w[j] * e * e;
      wsum += g_w[j];
   }
   if(wsum <= 0.0)
      return(0.0);

   if(g_band_mode == SOB_BAND_Q68 || g_band_mode == SOB_BAND_Q95) {
      ArraySort(g_res);
      const double q = (g_band_mode == SOB_BAND_Q68 ? 0.68 : 0.95);
      int idx = (int)MathRound(q * (double)(n - 1));
      idx = IMin(IMax(idx, 0), n - 1);
      return(g_res[idx]);
   }
   if(g_band_mode == SOB_BAND_MAD) {
      ArraySort(g_res);
      const double med = ((n % 2) == 1) ? g_res[n / 2]
                         : 0.5 * (g_res[n / 2 - 1] + g_res[n / 2]);
      return(1.4826 * med);
   }
//--- weighted RMS with the effective parameter count removed
   const int dof = n - (g_level + 1);
   return(dof > 0 ? MathSqrt(sse / (double)dof) : MathSqrt(sse / (double)n));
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
//| Pick the winning complexity from the accumulated CV scores       |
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
//| Polynomial CV: the nested training prefixes share their weighted |
//| moments, so all checkpoints are fed by one single pass over the  |
//| window instead of refitting every prefix for every candidate.    |
//+------------------------------------------------------------------+
bool SelectLevelPoly(const double &src[], const int first, const int n,
                     const int level_max, int &out_level) {
   int folds = g_folds;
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

//--- running weighted moments of the prefix [0, j)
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
      const double w = g_w[j];
      double pw = 1.0;
      for(int k = 0; k <= 2 * level_max; k++) {
         mom[k] += w * pw;
         pw *= u;
      }
      pw = 1.0;
      for(int k = 0; k <= level_max; k++) {
         rhs[k] += w * y * pw;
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
                  sse += g_w[k] * e * e;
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
//| Complexity selection by expanding-window walk-forward validation |
//+------------------------------------------------------------------+
bool SelectLevel(const double &src[], const int first, const int n,
                 const int level_max, int &out_level) {
//--- the polynomial path reuses prefix moments, the spline basis does not
   if(g_model == SOB_POLY)
      return(SelectLevelPoly(src, first, n, level_max, out_level));

   int folds = g_folds;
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
            sse += g_w[k] * e * e;
         }
         cv_sse[lev] += wgt * sse;
         cv_wgt[lev] += wgt * (double)(t1 - t0);
      }
   }

   return(PickLevel(cv_sse, cv_wgt, level_max, out_level));
}

//+------------------------------------------------------------------+
//| Fit the window: weights, reference level, complexity, model      |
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

//--- WLS weights, built once and reused by every candidate
   ArrayResize(g_w, n);
   for(int j = 0; j < n; j++)
      g_w[j] = SelWeight(j, n);

//--- complexity
   int level = level_max;
   g_cv_mse = 0.0;
   if(g_auto_degree) {
      if(!SelectLevel(src, first, n, level_max, level))
         return(false);
   } else {
      level = IMin(IMax(g_fixed_degree, 1), level_max);
   }

//--- final fit over the whole window
   if(!FitCandidate(src, first, n, 0, 0, level, g_coef))
      return(false);
   g_level = level;
   if(g_model == SOB_SPLINE)
      BuildKnots(level);          // restore the knot vector of the selected span count

   g_resid = ComputeScale(src, first, n);
   if(!MathIsValidNumber(g_resid) || g_resid < 0.0)
      return(false);
   g_band = g_mult * g_resid;
   return(true);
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
   fUp[i] = (g_fill ? upper : EMPTY_VALUE);
   fLo[i] = (g_fill ? lower : EMPTY_VALUE);

//--- breakout arrow, placed outside the band that was broken
   if(g_show_signals) {
      if(bar_close > upper)
         arrUp[i] = upper + 0.35 * g_band;
      else
         arrUp[i] = EMPTY_VALUE;
      if(bar_close < lower)
         arrDn[i] = lower - 0.35 * g_band;
      else
         arrDn[i] = EMPTY_VALUE;
   } else {
      arrUp[i] = EMPTY_VALUE;
      arrDn[i] = EMPTY_VALUE;
   }

   slopeBuf[i] = slope;
   curvBuf[i]  = 0.0;               // filled by the caller when available
   levelBuf[i] = (double)g_level;
   scaleBuf[i] = g_resid;
   bandBuf[i]  = g_band;
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void ClearBar(const int i) {
   mBuf[i] = EMPTY_VALUE;
   uBuf[i] = EMPTY_VALUE;
   lBuf[i] = EMPTY_VALUE;
   fUp[i]  = EMPTY_VALUE;
   fLo[i]  = EMPTY_VALUE;
   arrUp[i] = EMPTY_VALUE;
   arrDn[i] = EMPTY_VALUE;
   mCol[i] = 0.0;
   uCol[i] = 0.0;
   lCol[i] = 0.0;
   slopeBuf[i] = EMPTY_VALUE;
   curvBuf[i]  = EMPTY_VALUE;
   levelBuf[i] = EMPTY_VALUE;
   scaleBuf[i] = EMPTY_VALUE;
   bandBuf[i]  = EMPTY_VALUE;
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void ResetBuffers() {
   ArrayInitialize(mBuf, EMPTY_VALUE);
   ArrayInitialize(uBuf, EMPTY_VALUE);
   ArrayInitialize(lBuf, EMPTY_VALUE);
   ArrayInitialize(fUp, EMPTY_VALUE);
   ArrayInitialize(fLo, EMPTY_VALUE);
   ArrayInitialize(pMidBuf, EMPTY_VALUE);
   ArrayInitialize(pUpBuf, EMPTY_VALUE);
   ArrayInitialize(pLoBuf, EMPTY_VALUE);
   ArrayInitialize(arrUp, EMPTY_VALUE);
   ArrayInitialize(arrDn, EMPTY_VALUE);
   ArrayInitialize(slopeBuf, EMPTY_VALUE);
   ArrayInitialize(curvBuf, EMPTY_VALUE);
   ArrayInitialize(levelBuf, EMPTY_VALUE);
   ArrayInitialize(scaleBuf, EMPTY_VALUE);
   ArrayInitialize(bandBuf, EMPTY_VALUE);
   ArrayInitialize(mCol, 0.0);
   ArrayInitialize(uCol, 0.0);
   ArrayInitialize(lCol, 0.0);
   g_prev_level = 0;
   g_last_alert_bar = -1;
}

//+------------------------------------------------------------------+
//| Projection (polynomial only: a spline lives inside [-1,+1])      |
//+------------------------------------------------------------------+
void BuildProjection(const int rates_total, const int anchor) {
   if(g_projection <= 0)
      return;

   const int from = IMax(rates_total - 1 - g_projection, 0);
   for(int i = from; i < rates_total; i++) {
      pMidBuf[i] = EMPTY_VALUE;
      pUpBuf[i]  = EMPTY_VALUE;
      pLoBuf[i]  = EMPTY_VALUE;
   }
   if(g_model != SOB_POLY)
      return;

   for(int m = 1; m <= g_projection; m++) {
      const int idx = rates_total - 1 + m - g_projection;
      if(idx < 0 || idx >= rates_total)
         continue;
      const int ahead = (rates_total - 1 + m) - anchor;
      if(ahead <= 0)
         continue;

      double c1, c2;
      const double u = 1.0 + (double)ahead * g_scale;
      const double pv = g_yref + ModelEval(u, c1, c2);
      double half = g_band;
      if(g_fan)
         half *= MathSqrt(1.0 + (double)ahead / (double)IMax(g_period, 1));
      pMidBuf[idx] = pv;
      pUpBuf[idx]  = pv + half;
      pLoBuf[idx]  = pv - half;
   }
}

//+------------------------------------------------------------------+
//| On-chart info panel                                              |
//+------------------------------------------------------------------+
void InfoSet(const int line, const string text) {
   const string name = g_obj_prefix + IntegerToString(line);
   if(ObjectFind(0, name) < 0) {
      if(!ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0))
         return;
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, 12);
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, 18 + 16 * line);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 8);
      ObjectSetString(0, name, OBJPROP_FONT, "Consolas");
   }
   ObjectSetInteger(0, name, OBJPROP_COLOR, g_info_color);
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
//| Signal evaluation on the last closed bar                         |
//+------------------------------------------------------------------+
void CheckSignals(const int rates_total, const int bar, const double &price[],
                  const double scale_value) {
   if(bar < 1 || bar >= rates_total)
      return;
   if(bar == g_last_alert_bar)
      return;                                  // already reported for this bar
   if(mBuf[bar] == EMPTY_VALUE || uBuf[bar] == EMPTY_VALUE)
      return;
   g_last_alert_bar = bar;

   const double close_px = price[bar];
   const double upper = uBuf[bar];
   const double lower = lBuf[bar];
   const double half  = 0.5 * (upper - lower);

   string reason = "";
   if(close_px > upper)
      reason = StringFormat("close %.5g above upper band %.5g", close_px, upper);
   else if(close_px < lower)
      reason = StringFormat("close %.5g below lower band %.5g", close_px, lower);
   else {
      //--- slope flip
      const int prev = bar - 1;
      if(slopeBuf[prev] != EMPTY_VALUE && slopeBuf[bar] != EMPTY_VALUE) {
         if(slopeBuf[prev] > 0.0 && slopeBuf[bar] < 0.0)
            reason = "slope flipped down";
         else if(slopeBuf[prev] < 0.0 && slopeBuf[bar] > 0.0)
            reason = "slope flipped up";
      }
      //--- band width squeeze
      if(reason == "" && half > 0.0) {
         double avg = 0.0;
         int cnt = 0;
         for(int k = 1; k <= 20; k++) {
            const int i = bar - k;
            if(i < 0 || uBuf[i] == EMPTY_VALUE)
               break;
            avg += 0.5 * (uBuf[i] - lBuf[i]);
            cnt++;
         }
         if(cnt >= 10) {
            avg /= (double)cnt;
            if(half < SOB_SQZ_RATIO * avg)
               reason = StringFormat("band width squeeze %.5g < %.0f%% of %.5g",
                                     half, SOB_SQZ_RATIO * 100.0, avg);
         }
      }
   }
   if(reason == "")
      return;

   const string msg = StringFormat("%s %s %s: %s", g_short_name,
                                   _Symbol, EnumToString(_Period), reason);
   if(g_alert_popup)
      Alert(msg);
   if(g_alert_push)
      SendNotification(msg);
//--- scale_value is available for callers that want to log band context
}

//+------------------------------------------------------------------+
//| Initialisation                                                   |
//+------------------------------------------------------------------+
int OnInit() {
   g_model        = InpModel;
   g_period       = IMax(InpPeriod, 10);
   g_max_degree   = IMin(IMax(InpMaxDegree, 1), SOB_MAX_DEGREE);
   g_auto_degree  = InpAutoDegree;
   g_fixed_degree = IMin(IMax(InpFixedDegree, 1), g_max_degree);
   g_folds        = IMin(IMax(InpCVFolds, 2), 10);
   g_half_life    = (InpHalfLife > 0.0 ? InpHalfLife : 0.0);
   g_band_mode    = InpBandMode;
   g_mult         = (InpBandMult > 0.0 ? InpBandMult : 0.0);
   g_move_period  = IMax(InpAtrPeriod, 2);
   g_fill         = InpFillBands;
   g_projection   = IMin(IMax(InpProjection, 0), 500);
   g_fan          = InpFanProjection;
   g_mode         = InpCalcMode;
   g_closed_only  = InpClosedBarsOnly;
   g_max_bars     = IMax(InpMaxBars, 0);
   g_live_ms      = IMax(InpLiveThrottle, 10);
   g_show_signals = InpShowSignals;
   g_alert_popup  = InpAlertPopup;
   g_alert_push   = InpAlertPush;
   g_show_info    = InpShowInfo;
   g_info_color   = InpInfoColor;

   g_use_dyn      = InpUseDynamicPeriod;
   g_dyn_target   = IMax(InpDynTargetPeriod, 1);
   g_dyn_days     = IMax(InpDynDayPeriod, 1);
   g_dyn_location = DMin(DMax(InpDynLocation, -100.0), 100.0);

   if(InpPeriod != g_period)
      PrintFormat("%s: InpPeriod=%d clamped to %d.", "SelfOptimizerBands", InpPeriod, g_period);
   if(InpMaxDegree != g_max_degree)
      PrintFormat("SelfOptimizerBands: InpMaxDegree=%d clamped to %d.", InpMaxDegree, g_max_degree);
   if(InpCVFolds != g_folds)
      PrintFormat("SelfOptimizerBands: InpCVFolds=%d clamped to %d.", InpCVFolds, g_folds);
   if(InpBandMult != g_mult)
      PrintFormat("SelfOptimizerBands: InpBandMult=%.3f is negative, using %.3f.", InpBandMult, g_mult);
   if(InpLiveThrottle != g_live_ms)
      PrintFormat("SelfOptimizerBands: InpLiveThrottle=%d clamped to %d ms.", InpLiveThrottle, g_live_ms);

   const int min_period = g_max_degree + 6;
   g_min_period = min_period;   // also the lower bound of the dynamic window
   if(g_period < min_period) {
      g_period = min_period;
      PrintFormat("SelfOptimizerBands: window raised to %d bars for complexity %d.",
                  g_period, g_max_degree);
   }

//--- dynamic fit window: replaces the fixed window when enabled
   g_dyn_changed = false;
   if(g_use_dyn) {
      if(!g_dyn.Init(_Symbol, g_dyn_target, g_dyn_days, g_dyn_location)) {
         Print("SelfOptimizerBands: CDynamicPeriod::Init() failed - M1/D1 history is not ready. "
               "Falling back to the fixed window InpPeriod.");
         g_use_dyn = false;
      } else {
         g_period = DynWindowBars();
         PrintFormat("SelfOptimizerBands: dynamic window %d minutes -> %d bars "
                     "(target %d min, profile %d days).",
                     g_dyn.GetEffectivePeriod(), g_period, g_dyn_target, g_dyn_days);
      }
   } else if(InpDynTargetPeriod != g_dyn_target || InpDynDayPeriod != g_dyn_days)
      Print("SelfOptimizerBands: dynamic window inputs are ignored because "
            "InpUseDynamicPeriod is false.");

//--- a spline cannot be extrapolated outside its knot domain
   if(g_model == SOB_SPLINE && g_projection > 0) {
      g_projection = 0;
      Print("SelfOptimizerBands: projection disabled for the B-spline model "
            "(a spline is only defined inside its knot domain).");
   }
   if(g_mode == SOB_LIVE && g_closed_only)
      Print("SelfOptimizerBands: LIVE mode refits the forming bar, so its value "
            "changes until the bar closes.");

//--- buffers
   SetIndexBuffer(0, mBuf, INDICATOR_DATA);
   SetIndexBuffer(1, mCol, INDICATOR_COLOR_INDEX);
   SetIndexBuffer(2, uBuf, INDICATOR_DATA);
   SetIndexBuffer(3, uCol, INDICATOR_COLOR_INDEX);
   SetIndexBuffer(4, lBuf, INDICATOR_DATA);
   SetIndexBuffer(5, lCol, INDICATOR_COLOR_INDEX);
   SetIndexBuffer(6, fUp, INDICATOR_DATA);
   SetIndexBuffer(7, fLo, INDICATOR_DATA);
   SetIndexBuffer(8, pMidBuf, INDICATOR_DATA);
   SetIndexBuffer(9, pUpBuf, INDICATOR_DATA);
   SetIndexBuffer(10, pLoBuf, INDICATOR_DATA);
   SetIndexBuffer(11, arrUp, INDICATOR_DATA);
   SetIndexBuffer(12, arrDn, INDICATOR_DATA);
   SetIndexBuffer(13, slopeBuf, INDICATOR_CALCULATIONS);
   SetIndexBuffer(14, curvBuf, INDICATOR_CALCULATIONS);
   SetIndexBuffer(15, levelBuf, INDICATOR_CALCULATIONS);
   SetIndexBuffer(16, scaleBuf, INDICATOR_CALCULATIONS);
   SetIndexBuffer(17, bandBuf, INDICATOR_CALCULATIONS);

//--- plots
   g_short_name = StringFormat("SOB(%d)", g_period);
   IndicatorSetString(INDICATOR_SHORTNAME, g_short_name);
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);

   for(int p = 0; p < 9; p++) {
      PlotIndexSetDouble(p, PLOT_EMPTY_VALUE, EMPTY_VALUE);
      PlotIndexSetInteger(p, PLOT_SHIFT, 0);
   }
   for(int p = 4; p < 7; p++)
      PlotIndexSetInteger(p, PLOT_SHIFT, g_projection);
   PlotIndexSetInteger(7, PLOT_ARROW, 233);
   PlotIndexSetInteger(8, PLOT_ARROW, 234);

   PlotIndexSetString(0, PLOT_LABEL, g_short_name + " middle");
   PlotIndexSetString(1, PLOT_LABEL, g_short_name + " upper");
   PlotIndexSetString(2, PLOT_LABEL, g_short_name + " lower");
   PlotIndexSetString(3, PLOT_LABEL, g_short_name + " channel");
   PlotIndexSetString(4, PLOT_LABEL, g_short_name + " project middle");
   PlotIndexSetString(5, PLOT_LABEL, g_short_name + " project upper");
   PlotIndexSetString(6, PLOT_LABEL, g_short_name + " project lower");
   PlotIndexSetString(7, PLOT_LABEL, g_short_name + " breakout up");
   PlotIndexSetString(8, PLOT_LABEL, g_short_name + " breakout down");

//--- object prefix must stay unique per instance and symbol/timeframe
   g_obj_prefix = StringFormat("SOB_%d_%s_%d_", ChartID(), _Symbol, g_period);
   InfoClear();
   g_last_calc_ms = 0;
   g_last_rates = -1;
   g_last_alert_bar = -1;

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

//--- LIVE mode: throttle the refresh of the forming bar
   if(g_mode == SOB_LIVE && pc > 0 && rates_total == g_last_rates &&
         (GetTickCount() - g_last_calc_ms) < (uint)g_live_ms)
      return(rates_total);

//--- dynamic window: refresh the activity profile, follow the effective period
   if(g_use_dyn) {
      g_dyn.Update();
      const int dyn_period = DynWindowBars();
      if(dyn_period != g_period) {
         g_period      = dyn_period;
         g_dyn_changed = true;
         g_short_name  = StringFormat("SOB(%d)", g_period);
         IndicatorSetString(INDICATOR_SHORTNAME, g_short_name);
      }
   }

   const int first_need = g_period - 1;
   int last_usable = rates_total - 1;
   if(g_mode != SOB_LIVE && g_closed_only)
      last_usable = rates_total - 2;

   if(last_usable < first_need) {
      if(g_show_info) {
         InfoSet(0, StringFormat("%s waiting for history: %d / %d bars",
                                 g_short_name, rates_total, first_need + 1));
         for(int i = 1; i < SOB_INFO_LINES; i++)
            InfoSet(i, "");
      }
      return(0);
   }

   bool fitted = false;
   const int anchor = last_usable;

   if(g_mode == SOB_ANCHOR) {
      const int first = anchor - g_period + 1;
      if(FitWindow(price, first, g_period)) {
         fitted = true;
         if(g_cache_ok) {
            //--- reuse the evaluation already made by ComputeScale
            for(int i = first; i <= anchor; i++) {
               const int j = i - first;
               StoreBar(i, price[i], g_pv[j], g_slope[j]);
               curvBuf[i] = g_curv[j];
            }
         } else {
            for(int i = first; i <= anchor; i++) {
               double c1, c2;
               const double u  = ((double)(i - first) - g_half) * g_scale;
               const double pv = g_yref + ModelEval(u, c1, c2);
               StoreBar(i, price[i], pv, c1 * g_scale);
               curvBuf[i] = c2 * g_scale * g_scale;
            }
         }
         for(int i = anchor + 1; i < rates_total; i++)
            ClearBar(i);
      }
   } else {
      int start = (pc > 0 ? pc - 1 : first_need);
      if(start < first_need)
         start = first_need;
      if(g_max_bars > 0) {
         const int limit = rates_total - g_max_bars;
         if(limit > start)
            start = limit;
      }

      //--- the dynamic window moved: keep already published bars frozen
      if(g_dyn_changed && pc > 0) {
         if(start < last_usable)
            start = last_usable;
         g_dyn_changed = false;
      }

      for(int i = start; i <= last_usable; i++) {
         if(!FitWindow(price, i - g_period + 1, g_period)) {
            ClearBar(i);
            continue;
         }
         double c1, c2;
         const double pv = g_yref + ModelEval(1.0, c1, c2);
         StoreBar(i, price[i], pv, c1 * g_scale);
         curvBuf[i] = c2 * g_scale * g_scale;
         fitted = true;
      }
      if(g_mode == SOB_ROLLING && g_closed_only)
         ClearBar(rates_total - 1);
   }

   if(fitted)
      BuildProjection(rates_total, anchor);

//--- signals only for a freshly closed bar, never during the first pass
   if(pc > 0 && fitted && (g_alert_popup || g_alert_push))
      CheckSignals(rates_total, anchor, price, g_resid);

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
      InfoSet(4, StringFormat("mode %s  half-life %.1f  wf blocks %d",
                              (g_mode == SOB_ANCHOR ? "anchor" : (g_mode == SOB_LIVE ? "live" : "rolling")),
                              g_half_life, g_folds));
   }

   g_last_calc_ms = GetTickCount();
   g_last_rates   = rates_total;
   return(rates_total);
}
//+------------------------------------------------------------------+

