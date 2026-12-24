//+------------------------------------------------------------------+
//|                                                 MassSpringMA.mq5 |
//|                                  Copyright 2026, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.16"
#property strict

//+------------------------------------------------------------------+
//| MassSpringMA.mq5                                                 |
//+------------------------------------------------------------------+
#property indicator_chart_window
#property indicator_buffers 2
#property indicator_plots   1

#property indicator_label1  "MassSpringMA"
#property indicator_type1   DRAW_COLOR_LINE
#property indicator_color1  clrDarkGray,clrDodgerBlue,clrDarkOrange
#property indicator_width1  2

#include <MassSpringMA\MassSpringMA.mqh>


//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+

enum ENUM_MASS_SPRING_SOURCE
{
   SOURCE_TICK,
   SOURCE_CANDLE
};

enum ENUM_MASS_SPRING_TIMEFRAME
{
   TIMEFRAME_M1,
   TIMEFRAME_CHART
};

enum ENUM_MASS_SPRING_MODE
{
   MODE_FIXED,   // fixed inputs
   // FIXED - fixed inputs, no keyboard, no chart comment
   MODE_INTERACTIVE    // keyboard tuning
   // INTERACTIVE - keyboard tuning and on-chart status comment
};

enum ENUM_MASS_SPRING_INPUT
{
   INPUT_MASS_STIFFNESS_DAMPING,   // Mass-Stiffness-Damping
   INPUT_WAVELENGTH_DAMPING_RATIO  // Wavelength-DampingRatio
};

input group "=== Data Source ==="

input ENUM_MASS_SPRING_SOURCE InpSource = SOURCE_TICK;
input ENUM_MASS_SPRING_TIMEFRAME InpTimeframe = TIMEFRAME_CHART;

input group "=== Parameter Mode ==="

input ENUM_MASS_SPRING_INPUT InpInputMode = INPUT_MASS_STIFFNESS_DAMPING;

input group "=== Mass Spring Parameters ==="

input double InpMass      = 1.0;
input double InpStiffness = 0.1;
input double InpDamping   = 0.5;

input group "=== Wavelength Parameters ==="

input double InpWavelength   = 3.16227766016838;   // Wavelength (bars, only positive)
input double InpDampingRatio = 0.79056941504209;   // Damping ratio (only positive)

input group "=== Display ==="

input int   InpWidth = 2;

input group "=== Velocity Colors ==="

input double InpVelocityThreshold   = 0.50;   // Velocity threshold (only positive)
input double InpVelocityGrayPercent = 50.0;   // Gray threshold (%) (only positive)

input group "=== Interaction ==="

input ENUM_MASS_SPRING_MODE InpMode = MODE_INTERACTIVE;

//+------------------------------------------------------------------+
//| Keyboard step sizes                                              |
//+------------------------------------------------------------------+

#define MASS_STEP      0.1
#define STIFFNESS_STEP 0.01
#define DAMPING_STEP   0.05
#define VELOCITY_STEP  0.05
#define GRAY_STEP      0.05
#define WAVELENGTH_STEP 0.1
#define DRATIO_STEP    0.05

#define MIN_MASS       0.1
#define MIN_VELOCITY   0.0
#define MIN_GRAY       0.0
#define MIN_WAVELENGTH 1.0    // keeps the explicit integrator stable
#define MIN_DRATIO     0.0

//--- Integrator limits (tick mode).
//    A single sub-step never exceeds SPRING_MAX_SUBSTEP of a source bar,
//    and a tick gap never advances the spring more than SPRING_MAX_GAP.
#define SPRING_MAX_SUBSTEP 0.25
#define SPRING_MAX_GAP     4.0

//+------------------------------------------------------------------+
//| Global Variables                                                 |
//+------------------------------------------------------------------+

double Buffer[];
double ColorBuffer[];

//--- Velocity color indexes (order follows indicator_color1)
#define COLOR_IDX_GRAY   0
#define COLOR_IDX_BLUE   1
#define COLOR_IDX_ORANGE 2

CMassSpringMA Spring;

datetime LastSourceTime = 0;

//--- Tick mode state
datetime TickBarTime = 0;   // Source bar currently being integrated
long     TickLastMsc = 0;   // Last processed tick time in milliseconds

//--- Runtime parameters
double CurrentMass;
double CurrentStiffness;
double CurrentDamping;
double CurrentWavelength;
double CurrentDampingRatio;

//--- Velocity color thresholds (sanitized in OnInit)
double VelocityThreshold;
double VelocityGrayLevel;
double VelocityGrayFactor;

//--- Keyboard state
bool NPressed = false;

//+------------------------------------------------------------------+
//| Read the effective parameters back from the spring               |
//+------------------------------------------------------------------+

void SyncRuntimeParameters()
{
   CurrentMass         = Spring.GetMass();
   CurrentStiffness    = Spring.GetStiffness();
   CurrentDamping      = Spring.GetDamping();
   CurrentWavelength   = Spring.GetWavelength();
   CurrentDampingRatio = Spring.GetDampingRatio();
}

//+------------------------------------------------------------------+
//| Update Mass Spring parameters                                    |
//+------------------------------------------------------------------+

void UpdateParameters()
{
   if(InpInputMode == INPUT_WAVELENGTH_DAMPING_RATIO)
   {
      Spring.SetWavelength(CurrentWavelength);
      Spring.SetDampingRatio(CurrentDampingRatio);
   }
   else
   {
      Spring.SetMass(CurrentMass);
      Spring.SetStiffness(CurrentStiffness);
      Spring.SetDamping(CurrentDamping);
   }

   SyncRuntimeParameters();

   // Force recalculation on the next tick so the new parameters become visible.
   ForceRecalculation();
}

//+------------------------------------------------------------------+
//| Redraw the colored chain after a coloring change                 |
//+------------------------------------------------------------------+

void ForceRecalculation()
{
   // Colors are rebuilt from stored velocities; no re-integration.
   LastSourceTime = 0;
   TickBarTime    = 0;
   TickLastMsc    = 0;

   UpdateStatus();
}

//+------------------------------------------------------------------+
//| Update the velocity threshold (coloring only)                     |
//+------------------------------------------------------------------+

void UpdateVelocityThreshold()
{
   VelocityGrayLevel = VelocityThreshold * VelocityGrayFactor;

   ForceRecalculation();
}

//+------------------------------------------------------------------+
//| Update the gray level with the L key (coloring only)              |
//+------------------------------------------------------------------+

void UpdateVelocityGray()
{
   // Keep the gray/threshold ratio, so a later 'V' rescales the band.
   VelocityGrayFactor = (VelocityThreshold > 0.0)
      ? VelocityGrayLevel / VelocityThreshold
      : 0.0;

   ForceRecalculation();
}

//+------------------------------------------------------------------+
//| Display Mass Spring status                                       |
//+------------------------------------------------------------------+

void UpdateStatus()
{
   string text =
      "MASS SPRING MA\n"
      "==============================\n";

   if(InpInputMode == INPUT_WAVELENGTH_DAMPING_RATIO)
   {
      text += "Mode      : Wavelength-DampingRatio\n";
   text += "\n";
      text += "Wavelength: " + DoubleToString(CurrentWavelength, 2) + "\n";
      text += "Damp Ratio: " + DoubleToString(CurrentDampingRatio, 3) + "\n";
      //text += "Mass      : " + DoubleToString(CurrentMass, 2) + "\n";
      //text += "Stiffness : " + DoubleToString(CurrentStiffness, 4) + "\n";
      //text += "Damping   : " + DoubleToString(CurrentDamping, 4) + "\n";
   }
   else
   {
      text += "Mode      : Mass-Stiffness-Damping\n";
   text += "\n";
      text += "Mass      : " + DoubleToString(CurrentMass, 2) + "\n";
      text += "Stiffness : " + DoubleToString(CurrentStiffness, 2) + "\n";
      text += "Damping   : " + DoubleToString(CurrentDamping, 2) + "\n";
   }

   text += "\n";
   //text += "Position  : " + DoubleToString(Spring.Value(), _Digits) + "\n";
   text += "Velocity  : " + DoubleToString(Spring.Velocity(), _Digits) + "\n";
   //text += "\n";
   text += "Vel Thresh: " + DoubleToString(VelocityThreshold, 2) + "\n";
   text += "Vel Gray  : " + DoubleToString(VelocityGrayLevel, 2) + "\n";
   text += "\n";
   text += "------------------------------\n";

   if(InpInputMode == INPUT_WAVELENGTH_DAMPING_RATIO)
   {
      text += "W / N+W : Change Wavelength\n";
      text += "D / N+D : Change Damp Ratio\n";
   }
   else
   {
      text += "M / N+M : Change Mass\n";
      text += "D / N+D : Change Damping\n";
      text += "S / N+S : Change Stiffness\n";
   }

   text += "V / N+V : Change Vel Thresh\n";
   text += "L / N+L : Change Vel Gray\n";
   text += "Hold N to decrease";

   Comment(text);
}

//+------------------------------------------------------------------+
//| Initialization                                                   |
//+------------------------------------------------------------------+

int OnInit()
{
   SetIndexBuffer(0, Buffer, INDICATOR_DATA);
   ArraySetAsSeries(Buffer, true);

   SetIndexBuffer(1, ColorBuffer, INDICATOR_COLOR_INDEX);
   ArraySetAsSeries(ColorBuffer, true);

   PlotIndexSetInteger(0, PLOT_COLOR_INDEXES, 3);
   PlotIndexSetInteger(0, PLOT_LINE_WIDTH, InpWidth);

   IndicatorSetString(
      INDICATOR_SHORTNAME,
      "Mass Spring MA"
   );

   //--- Initialize runtime parameters
   CurrentMass      = MathMax(MIN_MASS, InpMass);
   CurrentStiffness = MathMax(0.0, InpStiffness);
   CurrentDamping   = MathMax(0.0, InpDamping);

   CurrentWavelength   = MathMax(MIN_WAVELENGTH, InpWavelength);
   CurrentDampingRatio = MathMax(MIN_DRATIO, InpDampingRatio);

   //--- Sanitize velocity color thresholds
   VelocityThreshold  = MathMax(MIN_VELOCITY, InpVelocityThreshold);
   VelocityGrayFactor = MathMin(100.0, MathMax(0.0, InpVelocityGrayPercent)) / 100.0;
   VelocityGrayLevel  = VelocityThreshold * VelocityGrayFactor;

   if(InpInputMode == INPUT_WAVELENGTH_DAMPING_RATIO)
      Spring.Configure(CurrentWavelength, CurrentDampingRatio);
   else
      Spring.Configure(CurrentMass, CurrentStiffness, CurrentDamping);

   SyncRuntimeParameters();

   LastSourceTime = 0;
   TickBarTime    = 0;
   TickLastMsc    = 0;

   if(InpMode == MODE_INTERACTIVE)
      UpdateStatus();

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Keyboard events                                                  |
//+------------------------------------------------------------------+

void OnChartEvent(
   const int id,
   const long &lparam,
   const double &dparam,
   const string &sparam
)
{
   //--- Keyboard interaction exists in INTERACTIVE mode only.
   if(InpMode != MODE_INTERACTIVE)
      return;

   int key = (int)lparam;

   //--- N pressed
   if(id == CHARTEVENT_KEYDOWN && key == 'N')
   {
      NPressed = true;
      UpdateStatus();
      return;
   }

   //--- N released
   if(id == CHARTEVENT_KEYUP && key == 'N')
   {
      NPressed = false;
      UpdateStatus();
      return;
   }

   if(id != CHARTEVENT_KEYDOWN)
      return;

   //--- Ignore keyboard auto-repeat
   if(dparam > 1)
      return;

   int change = NPressed ? -1 : 1;

   bool changed = true;

   switch(key)
   {
      case 'M':
         if(InpInputMode != INPUT_MASS_STIFFNESS_DAMPING)
         {
            changed = false;
            break;
         }

         CurrentMass = MathMax(
            MIN_MASS,
            CurrentMass + change * MASS_STEP
         );
         break;

      case 'D':
         if(InpInputMode == INPUT_WAVELENGTH_DAMPING_RATIO)
         {
            CurrentDampingRatio = MathMax(
               MIN_DRATIO,
               CurrentDampingRatio + change * DRATIO_STEP
            );
         }
         else
         {
            CurrentDamping = MathMax(
               0.0,
               CurrentDamping + change * DAMPING_STEP
            );
         }
         break;

      case 'S':
         if(InpInputMode != INPUT_MASS_STIFFNESS_DAMPING)
         {
            changed = false;
            break;
         }

         CurrentStiffness = MathMax(
            0.0,
            CurrentStiffness + change * STIFFNESS_STEP
         );
         break;

      case 'W':
         if(InpInputMode != INPUT_WAVELENGTH_DAMPING_RATIO)
         {
            changed = false;
            break;
         }

         CurrentWavelength = MathMax(
            MIN_WAVELENGTH,
            CurrentWavelength + change * WAVELENGTH_STEP
         );
         break;

      case 'V':
         VelocityThreshold = MathMax(
            MIN_VELOCITY,
            VelocityThreshold + change * VELOCITY_STEP
         );
         break;

      case 'L':
         VelocityGrayLevel = MathMin(
            VelocityThreshold,
            MathMax(
               MIN_GRAY,
               VelocityGrayLevel + change * GRAY_STEP
            )
         );
         break;

      default:
         changed = false;
         break;
   }

   if(!changed)
      return;

   //--- Velocity thresholds only change the coloring, not the spring.
   if(key == 'V')
      UpdateVelocityThreshold();
   else if(key == 'L')
      UpdateVelocityGray();
   else
      UpdateParameters();
}

//+------------------------------------------------------------------+
//| Deinitialization                                                 |
//+------------------------------------------------------------------+

void OnDeinit(const int reason)
{
   Comment("");
}

//+------------------------------------------------------------------+
//| Candle Price                                                     |
//+------------------------------------------------------------------+

double GetCandlePrice(const MqlRates &candle)
{
   if(candle.close >= candle.open)
      return (candle.close + candle.high) / 2.0;

   return (candle.close + candle.low) / 2.0;
}

//+------------------------------------------------------------------+
//| Timeframe that drives the simulation                             |
//+------------------------------------------------------------------+

ENUM_TIMEFRAMES ResolveSourceTimeframe()
{
   if(InpTimeframe == TIMEFRAME_M1)
      return PERIOD_M1;

   return (ENUM_TIMEFRAMES)_Period;
}

//+------------------------------------------------------------------+
//| Color index for a spring velocity                                |
//|                                                                  |
//| 0 = below gray level, 1 = gray level..threshold, 2 = threshold+. |
//+------------------------------------------------------------------+

int VelocityColorIndex(const double velocity)
{
   double speed = MathAbs(velocity);

   if(speed >= VelocityThreshold)
      return COLOR_IDX_ORANGE;

   if(speed < VelocityGrayLevel)
      return COLOR_IDX_GRAY;

   return COLOR_IDX_BLUE;
}

//+------------------------------------------------------------------+
//| Advance the spring by dt source-bar units                        |
//|                                                                  |
//| dt is split into sub-steps so that a large tick gap cannot make   |
//| the explicit integrator diverge. Total applied time is preserved. |
//+------------------------------------------------------------------+

void AdvanceSpring(const double target, double dt)
{
   if(dt <= 0.0 || !MathIsValidNumber(dt))
      return;

   if(dt > SPRING_MAX_GAP)
      dt = SPRING_MAX_GAP;

   double remaining = dt;

   while(remaining > 1e-12)
   {
      double step = MathMin(remaining, SPRING_MAX_SUBSTEP);

      Spring.Update(target, step);

      remaining -= step;
   }
}

//+------------------------------------------------------------------+
//| Rebuild the spring chain over completed source bars (tick mode)   |
//|                                                                  |
//| The chain uses one dt = 1.0 step per completed bar, exactly like  |
//| SOURCE_CANDLE, so both modes agree at every bar boundary.         |
//+------------------------------------------------------------------+

bool RebuildTickHistory(
   const int rates_total,
   const datetime &time[],
   const ENUM_TIMEFRAMES source_tf
)
{
   ArrayInitialize(Buffer, EMPTY_VALUE);
   ArrayInitialize(ColorBuffer, 0);
   Spring.Reset();

   int total_bars = Bars(_Symbol, source_tf);

   if(total_bars < 2)
      return false;

   MqlRates source[];

   ArraySetAsSeries(source, true);

   int copied = CopyRates(
      _Symbol,
      source_tf,
      0,
      total_bars,
      source
   );

   if(copied < 2)
      return false;

   double spring_values[];
   double spring_speed[];

   ArrayResize(spring_values, copied);
   ArraySetAsSeries(spring_values, true);

   ArrayResize(spring_speed, copied);
   ArraySetAsSeries(spring_speed, true);

   ArrayInitialize(spring_values, EMPTY_VALUE);
   ArrayInitialize(spring_speed, 0.0);

   // Oldest to newest, completed bars only (index 0 is still forming).
   for(int i = copied - 1; i >= 1; i--)
   {
      double price = GetCandlePrice(source[i]);

      spring_values[i] = Spring.Update(price, 1.0);
      spring_speed[i]  = Spring.Velocity();
   }

   // Current bar inherits the last completed value until ticks refine it.
   spring_values[0] = spring_values[1];
   spring_speed[0]  = spring_speed[1];

   for(int i = rates_total - 1; i >= 0; i--)
   {
      int shift = iBarShift(
         _Symbol,
         source_tf,
         time[i],
         false
      );

      if(shift >= 0 && shift < copied)
      {
         Buffer[i]      = spring_values[shift];
         ColorBuffer[i] = (double)VelocityColorIndex(spring_speed[shift]);
      }
   }

   return true;
}

//+------------------------------------------------------------------+
//| Calculate                                                        |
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

   ArraySetAsSeries(time, true);

   //===============================================================
   // TICK MODE
   //
   // The spring is integrated on the real tick timeline, but time is
   // expressed in source-bar units:
   //    dt = elapsed_seconds / PeriodSeconds(source_tf)
   // One completed bar therefore advances the spring by ~1.0, exactly
   // like SOURCE_CANDLE, while the curve also moves inside the bar.
   //
   // History is rebuilt from completed bars only, so a full
   // recalculation (history load, timeframe change, template load)
   // does not wipe the past.
   //===============================================================

   if(InpSource == SOURCE_TICK)
   {
      ENUM_TIMEFRAMES source_tf = ResolveSourceTimeframe();
      int period_seconds        = PeriodSeconds(source_tf);

      if(period_seconds <= 0)
         return prev_calculated;

      MqlTick tick;

      if(!SymbolInfoTick(_Symbol, tick))
         return prev_calculated;

      datetime bar_time = iTime(_Symbol, source_tf, 0);

      if(bar_time == 0)
         return prev_calculated;

      //--- Full recalculation or first tick of a new source bar.
      if(prev_calculated == 0 || bar_time != TickBarTime)
      {
         if(!RebuildTickHistory(rates_total, time, source_tf))
            return prev_calculated;

         TickBarTime = bar_time;
         TickLastMsc = (long)bar_time * 1000;
      }

      //--- Integrate every tick received since the previous calculation.
      if(TickLastMsc <= 0)
         TickLastMsc = (long)bar_time * 1000;

      if(tick.time_msc > TickLastMsc)
      {
         MqlTick ticks[];

         int copied_ticks = CopyTicksRange(
            _Symbol,
            ticks,
            COPY_TICKS_ALL,
            TickLastMsc + 1,
            tick.time_msc
         );

         long processed_msc = TickLastMsc;

         for(int k = 0; k < copied_ticks; k++)
         {
            if(ticks[k].bid <= 0.0)
               continue;

            // Ignore out-of-order or duplicated stamps.
            if(ticks[k].time_msc <= processed_msc)
               continue;

            double elapsed_seconds =
               (double)(ticks[k].time_msc - processed_msc) / 1000.0;

            AdvanceSpring(
               ticks[k].bid,
               elapsed_seconds / (double)period_seconds
            );

            processed_msc = ticks[k].time_msc;
         }

         TickLastMsc = processed_msc;
      }

      Buffer[0]      = Spring.Value();
      ColorBuffer[0] = (double)VelocityColorIndex(Spring.Velocity());

      if(InpMode == MODE_INTERACTIVE)
         UpdateStatus();

      return rates_total;
   }

   //===============================================================
   // CANDLE MODE
   //===============================================================

   ENUM_TIMEFRAMES source_tf = ResolveSourceTimeframe();

   datetime current_source_time =
      iTime(_Symbol, source_tf, 0);

   if(current_source_time == 0)
      return prev_calculated;

   // Recalculate only when a new source candle appears.
   if(prev_calculated > 0 &&
      current_source_time == LastSourceTime)
   {
      return rates_total;
   }

   LastSourceTime = current_source_time;

   Spring.Reset();

   int total_bars = Bars(_Symbol, source_tf);

   if(total_bars < 2)
      return prev_calculated;

   MqlRates source[];

   ArraySetAsSeries(source, true);

   int copied = CopyRates(
      _Symbol,
      source_tf,
      0,
      total_bars,
      source
   );

   if(copied < 2)
      return prev_calculated;

   //===============================================================
   // MASS-SPRING CALCULATION
   //===============================================================

   double spring_values[];
   double spring_speed[];

   ArrayResize(spring_values, copied);
   ArraySetAsSeries(spring_values, true);

   ArrayResize(spring_speed, copied);
   ArraySetAsSeries(spring_speed, true);

   ArrayInitialize(spring_values, EMPTY_VALUE);
   ArrayInitialize(spring_speed, 0.0);

   // Oldest to newest.
   // Exclude the currently forming candle (index 0).

   for(int i = copied - 1; i >= 1; i--)
   {
      double price = GetCandlePrice(source[i]);

      spring_values[i] = Spring.Update(price);
      spring_speed[i]  = Spring.Velocity();
   }

   // Current candle displays the latest completed value.
   spring_values[0] = spring_values[1];
   spring_speed[0]  = spring_speed[1];

   //===============================================================
   // MAP SOURCE VALUES TO CHART
   //===============================================================

   ArrayInitialize(Buffer, EMPTY_VALUE);
   ArrayInitialize(ColorBuffer, 0);

   for(int i = rates_total - 1; i >= 0; i--)
   {
      int shift = iBarShift(
         _Symbol,
         source_tf,
         time[i],
         false
      );

      if(shift >= 0 && shift < copied)
      {
         Buffer[i]      = spring_values[shift];
         ColorBuffer[i] = (double)VelocityColorIndex(spring_speed[shift]);
      }
   }

   if(InpMode == MODE_INTERACTIVE)
      UpdateStatus();

   return rates_total;
}

//+------------------------------------------------------------------+
/*
Parameter tuning
The parameters interact with each other. These are starting points for experimentation, 
not universal presets.

Profile        Mass  Stiffness   Damping
Smooth         1.0   0.05        0.8
Balanced       1.0	0.15        0.5
Responsive     1.0	0.4         0.5
Oscillating    1.0	0.5         0.1

Important: This is a discrete simulation with a fixed time step. 
Large stiffness and low damping can make the numerical integration unstable. 
Start with small stiffness values.

*/
