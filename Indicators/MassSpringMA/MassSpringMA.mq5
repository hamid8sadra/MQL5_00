//+------------------------------------------------------------------+
//|                                                 MassSpringMA.mq5 |
//|                                  Copyright 2026, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.22"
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
   SOURCE_TICK, // Tick
   SOURCE_CANDLE // Candle
};

enum ENUM_MASS_SPRING_TIMEFRAME
{
   TIMEFRAME_M1, // M1
   TIMEFRAME_CHART // Chart
};

enum ENUM_MASS_SPRING_CANDLE_PRICE
{
   CANDLE_PRICE_WICK,   // Wick
   // wick: (close + high/low) / 2
   CANDLE_PRICE_THREEPOINT //ThreePoint
   // 3-point: high, low or (high+low)/2, closest to MA
};

enum ENUM_MASS_SPRING_MODE
{
   MODE_FIXED, // Fixed
   // FIXED - fixed inputs, no keyboard, no chart comment
   MODE_INTERACTIVE // Interactive
   // INTERACTIVE - keyboard tuning and on-chart status comment
};

enum ENUM_MASS_SPRING_INPUT
{
   INPUT_MASS_STIFFNESS_DAMPING,    // Mass-Stiffness-Damping
   INPUT_WAVELENGTH_DAMPING_RATIO,  // Wavelength-DampingRatio
   INPUT_NATURAL_FREQ_DAMPING_FACTOR // NaturalFreq-DampingFactor
};

input group "=== Data Source ==="

input ENUM_MASS_SPRING_SOURCE InpSource = SOURCE_TICK;
input ENUM_MASS_SPRING_TIMEFRAME InpTimeframe = TIMEFRAME_CHART;
input ENUM_MASS_SPRING_CANDLE_PRICE InpCandlePriceMode = CANDLE_PRICE_WICK;   // Candle price (SOURCE_CANDLE only)

input group "=== Interaction ==="

input ENUM_MASS_SPRING_MODE InpMode = MODE_INTERACTIVE;

input group "=== Parameter Mode ==="

input ENUM_MASS_SPRING_INPUT InpInputMode = INPUT_MASS_STIFFNESS_DAMPING;
input bool                    InpAutoLoadPreset = false;   // Auto-load newest .set (ignores parameter inputs)

input group "=== Mass Spring Parameters ==="

input double InpMass      = 1.0;
input double InpStiffness = 0.1;
input double InpDamping   = 0.5;

input group "=== Wavelength Parameters ==="

input double InpWavelength   = 3.16227766016838;   // Wavelength (bars, only positive)
input double InpDampingRatio = 0.79056941504209;   // Overshoot/Lag (only positive) 

input group "=== Natural Frequency Parameters ==="

//--- omega = sqrt(k/m) in rad/bar. Reaction speed is 1/omega bars,
//--- the natural period is 2*pi/omega bars.
input double InpNaturalFreq   = 0.31622776601684;  // Natural frequency omega [rad/bar]
//--- delta = zeta / zeta*. 1.0 = critical damping of this integrator
//--- (no overshoot), below 1 overshoots, above 1 is monotone but slower.
input double InpDampingFactor = 1.0;               // Damping factor delta = zeta/zeta* 

input group "=== Spring Force ==="

input double InpSpringPower = 1.0;   // Spring power (force ~ distance^power, 1 = linear)

input group "=== Velocity Colors ==="

input double InpVelocityThreshold   = 0.50;   // Velocity threshold on |v|^power (only positive)
input double InpVelocityGrayPercent = 50.0;   // Gray threshold (% of velocity threshold)
input double InpVelocityPower       = 1.0;    // Velocity power for threshold mapping (1 = linear)

input group "=== Grid Search (optimizer) ==="

//--- Index based parameter grid for the Strategy Tester optimizer.
//--- Each index selects one slot of a hard coded table (see GRID_* below),
//--- so an optimizer pass sweeps a small set of sane values instead of a
//--- continuous range. -1 keeps the value from the inputs above, so only
//--- the parameters you actually want to sweep need a range in the tester.
//--- In grid mode the preset auto-load is disabled: one pass = one point.
//--- The index -> value map is printed once (single run only) and written
//--- to the [grid] section of the CSV metadata.
input bool InpGridSearch          = false;  // Use the index grid below
input int  InpGridInputMode       = -1;     // Parameter mode index (-1 = InpInputMode)
input int  InpGridCandlePrice     = -1;     // Candle price index (-1 = InpCandlePriceMode)
input int  InpGridMass            = -1;     // Mass index
input int  InpGridStiffness       = -1;     // Stiffness index
input int  InpGridDamping         = -1;     // Damping index
input int  InpGridWavelength      = -1;     // Wavelength index
input int  InpGridDampingRatio    = -1;     // Damping ratio index
input int  InpGridNaturalFreq     = -1;     // Natural frequency index
input int  InpGridDampingFactor   = -1;     // Damping factor index
input int  InpGridSpringPower     = -1;     // Spring power index
input int  InpGridVelGate         = -1;     // Velocity gate index (price/bar)
input int  InpGridVelGrayPercent  = -1;     // Velocity gray percent index
//--- The gate table is in price/bar and is calibrated for 3-digit FX on
//--- H1. Scale it once per symbol instead of re-tuning the table:
//--- e.g. 0.01 for EURUSD-like 5-digit quotes. Not meant to be optimized.
input double InpGridVelGateScale  = 1.0;    // Velocity gate scale (symbol calibration)

input group "=== Display ==="

input int   InpWidth = 2;

input group "=== Export ==="

//--- Writes <symbol>_<tf>_<time>.csv with every buffer, the velocity and the
//--- colour index when the run ends (OnDeinit). Single runs only: skipped
//--- during optimization, where it would write one file per pass.
input bool  InpExportCsv = false;   // Export buffers + colours to CSV at the end


//+------------------------------------------------------------------+
//| Keyboard step sizes                                              |
//+------------------------------------------------------------------+

#define MASS_STEP      0.1
#define STIFFNESS_STEP 0.01
#define DAMPING_STEP   0.05
#define VELOCITY_STEP  0.05
#define VELOCITY_POWER_STEP 0.1
#define GRAY_PERCENT_STEP 1.0
#define WAVELENGTH_STEP 0.1
#define DRATIO_STEP    0.05
#define NATURAL_FREQ_STEP 0.01
#define DFACTOR_STEP   0.05
#define SPRING_POWER_STEP 0.1

#define MIN_MASS       0.1
#define MIN_VELOCITY   0.0
#define MIN_VELOCITY_POWER 0.1
#define MAX_VELOCITY_POWER 10.0

#define MIN_WAVELENGTH 1.0    // keeps the explicit integrator stable
#define MIN_DRATIO     0.0

//--- Natural frequency range mirrors the wavelength range: 1.0 bar
//--- (omega 1.0) down to 31.622777 bars (omega 0.031623).
#define MIN_NATURAL_FREQ 0.031623
#define MAX_NATURAL_FREQ 1.0
#define MIN_DFACTOR      0.05
#define MIN_SPRING_POWER 0.1
#define MAX_SPRING_POWER 10.0

//--- Integrator limits (tick mode).
//    A single sub-step never exceeds SPRING_MAX_SUBSTEP of a source bar,
//    and a tick gap never advances the spring more than SPRING_MAX_GAP.
#define SPRING_MAX_SUBSTEP 0.25
#define SPRING_MAX_GAP     4.0

//--- Export flush interval in bars (InpExportCsv).
//    Small enough that a stopped test keeps most of its data, large enough
//    that file I/O stays invisible in the test duration.
#define EXPORT_FLUSH_BARS  20

//+------------------------------------------------------------------+
//| Grid search value tables (InpGridSearch)                         |
//|                                                                  |
//| One table per numeric parameter. The InpGrid* index inputs select |
//| a slot, so the Strategy Tester optimizer sweeps a small set of    |
//| sane values instead of a continuous range. Tables are ascending;  |
//| the slot order is the optimizer order.                            |
//|                                                                  |
//| The lists are deliberately coarse: they are meant to bracket a    |
//| behaviour (slow/fast spring, tight/loose gate), not to fine tune. |
//| Fine tuning is what the interactive keys are for.                 |
//+------------------------------------------------------------------+

const double GRID_MASS[4] =
   {0.5, 1.0, 2.0, 4.0};

//--- k = omega^2, so this is omega 0.1 .. 0.8 rad/bar.
const double GRID_STIFFNESS[10] =
   {0.01, 0.02, 0.04, 0.0625, 0.09, 0.10, 0.16, 0.25, 0.40, 0.64};

const double GRID_DAMPING[8] =
   {0.10, 0.20, 0.35, 0.50, 0.70, 1.00, 1.40, 2.00};

const double GRID_WAVELENGTH[12] =
   {1.5, 2.0, 2.5, 3.16227766, 4.0, 5.0, 6.3, 8.0, 10.0, 12.6, 16.0, 20.0};

const double GRID_DAMPING_RATIO[9] =
   {0.30, 0.50, 0.70, 0.85, 1.00, 1.30, 1.60, 2.00, 2.50};

const double GRID_NATURAL_FREQ[12] =
   {0.05, 0.08, 0.10, 0.125, 0.16, 0.20, 0.25, 0.31622777, 0.40, 0.50, 0.63, 0.80};

const double GRID_DAMPING_FACTOR[8] =
   {0.30, 0.50, 0.70, 0.85, 1.00, 1.20, 1.50, 2.00};

//--- 1.0 is the linear spring. Everything above it makes the restoring
//--- force scale dependent (force ~ distance^power in price units), which
//--- lets the spring drift far from price on high-priced symbols.
const double GRID_SPRING_POWER[6] =
   {1.0, 1.25, 1.5, 2.0, 2.5, 3.0};

//--- Velocity gate in price/bar, NOT in the |v|^power domain: the colour
//--- threshold is derived as threshold = gate^velocity_power, so the table
//--- stays valid for any InpVelocityPower. Calibrated for 3-digit FX on H1
//--- (gate 0.03 .. 0.16 covers the useful range there).
const double GRID_VEL_GATE[13] =
   {0.005, 0.010, 0.015, 0.020, 0.030, 0.045, 0.060, 0.075,
    0.090, 0.120, 0.160, 0.220, 0.300};

//--- Gray band as a percentage of the gate. 0 disables gray entirely.
const double GRID_VEL_GRAY_PERCENT[6] =
   {0.0, 25.0, 40.0, 50.0, 60.0, 75.0};

//--- KEY MAP ------------------------------------------------------
//--- Every keyboard key used in MODE_INTERACTIVE is defined here,
//--- once. To rebind a key change the right side of the define only;
//--- OnChartEvent() compares incoming keys against these names.
//--- Letters are character constants, their VK code equals ASCII.

#define KEY_DECREASE      'N'   // hold N to decrease instead of increase

#define KEY_PARAM_MASS       'M'   // mass        (Mass-Stiffness-Damping)
#define KEY_PARAM_DAMPING    'D'   // damping  /  damping ratio
#define KEY_PARAM_STIFFNESS  'S'   // stiffness   (Mass-Stiffness-Damping)
#define KEY_PARAM_WAVELENGTH 'W'   // wavelength  (Wavelength-DampingRatio)
#define KEY_PARAM_SPRING_POWER 'P'  // spring power (both parameter modes)
#define KEY_VEL_POWER        'O'   // velocity power, threshold mapping (coloring only)
#define KEY_VEL_THRESHOLD    'V'   // velocity threshold (coloring only)
#define KEY_VEL_GRAY         'L'   // velocity gray percent (coloring only)

#define KEY_SAVE_PRESET   'F'   // save current parameters as a .set file

//--- Save-preset button (MODE_INTERACTIVE only, chart object name)
#define PRESET_BUTTON_NAME "MSMA_SAVE_PRESET"
#define PRESET_BUTTON_TEXT "Press F to save params to Common / File"

//--- Presets go to Common\Files\<PRESET_COMMON_SUBFOLDER>. Set the
//--- string to "" to write into Common\Files directly.
#define PRESET_COMMON_SUBFOLDER "MassSpringMA"

//--- Timestamp used by the "; saved on ..." line of the preset file.
//--- true  -> local computer time (TimeLocal()).
//---          NOTE: in the Strategy Tester TimeLocal() returns the
//---          modeled test time, not the real wall clock.
//--- false -> server time (TimeCurrent()).
#define PRESET_USE_LOCAL_TIME 1   // 1 = local time, 0 = server time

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
double CurrentNaturalFreq;
double CurrentDampingFactor;
//--- CSV export (InpExportCsv). The buffers are captured on every completed
//--- calculation and written once in OnDeinit, so a tester run ends with a
//--- file holding exactly what was drawn.
datetime ExportTime[];
double   ExportOpen[];
double   ExportHigh[];
double   ExportLow[];
double   ExportClose[];
double   ExportSpring[];
double   ExportVelocity[];
double   ExportVelocityChart[];
double   ExportColor[];
int      ExportBars  = 0;
bool     ExportReady = false;

double CurrentSpringPower;

//--- Velocity color mapping (sanitized in OnInit)
double VelocityThreshold;
double VelocityGrayLevel;
double VelocityGrayFactor;
double VelocityPower;

//+------------------------------------------------------------------+
//| Velocity mapped into the threshold domain (coloring only)        |
//|                                                                  |
//| Returns |v|^power, always positive: the threshold and the gray   |
//| band are compared against this value only. Power 1.0 returns |v| |
//| unchanged, exactly like the original code.                       |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Keyboard step of the velocity threshold                          |
//|                                                                  |
//| The threshold lives in the |v|^power domain, so the base step is |
//| raised to the same power: power 1.0 keeps VELOCITY_STEP exactly. |
//+------------------------------------------------------------------+

double VelocityThresholdStep()
{
   return MathPow(VELOCITY_STEP, VelocityPower);
}

double VelocityMapped(const double velocity)
{
   double speed = MathAbs(velocity);

   if(VelocityPower == 1.0)
      return speed;

   return MathPow(speed, VelocityPower);
}

//--- Keyboard state
bool NPressed = false;

//--- Name of the last .set preset written (empty = none yet)
string LastPresetFile = "";

//--- Base name shared by the CSV export and its metadata sidecar, so both
//--- files of one run carry the same stamp even across a second boundary.
string ExportBaseFile = "";
datetime ExportLastStamp   = 0;   // last bar time already written to the CSV
int      ExportFlushedBars = 0;   // ExportBars at the last flush

//--- Runtime copies of the inputs the code reads directly. They equal the
//--- user inputs unless InpAutoLoadPreset replaced them with a preset.
ENUM_MASS_SPRING_INPUT CurrentInputMode   = INPUT_MASS_STIFFNESS_DAMPING;
ENUM_MASS_SPRING_CANDLE_PRICE CurrentCandlePriceMode = CANDLE_PRICE_WICK;
int                    CurrentWidth       = 2;
double                 CurrentGrayPercent = 50.0;

//--- Name of the preset applied in OnInit ("" = inputs were used)
string LoadedPresetFile = "";

//--- true when InpAutoLoadPreset is on and no usable preset was found.
//--- The indicator then stays idle: no calculation, no drawing.
bool PresetUnavailable = false;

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

   CurrentNaturalFreq   = Spring.GetNaturalFrequency();
   CurrentDampingFactor = Spring.GetDampingFactor();
   CurrentSpringPower  = Spring.GetSpringPower();
}

//+------------------------------------------------------------------+
//| Update Mass Spring parameters                                    |
//+------------------------------------------------------------------+

void UpdateParameters()
{
   //--- The spring power applies to both parameter modes.
   Spring.SetSpringPower(CurrentSpringPower);

   if(CurrentInputMode == INPUT_WAVELENGTH_DAMPING_RATIO)
   {
      Spring.SetWavelength(CurrentWavelength);
      Spring.SetDampingRatio(CurrentDampingRatio);
   }
   else if(CurrentInputMode == INPUT_NATURAL_FREQ_DAMPING_FACTOR)
   {
      //--- Frequency first: the damping factor is defined against it.
      Spring.SetNaturalFrequency(CurrentNaturalFreq);
      Spring.SetDampingFactor(CurrentDampingFactor);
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
//| Update the velocity threshold with the V key (coloring only)     |
//+------------------------------------------------------------------+

void UpdateVelocityThreshold()
{
   VelocityGrayLevel = VelocityThreshold * VelocityGrayFactor;

   ForceRecalculation();
}

//+------------------------------------------------------------------+
//| Update the gray threshold percent with the L key (coloring only) |
//+------------------------------------------------------------------+

void UpdateVelocityGray()
{
   // The gray level is a share of the threshold, so the band follows
   // the threshold automatically and never exceeds it.
   VelocityGrayFactor = CurrentGrayPercent / 100.0;
   VelocityGrayLevel  = VelocityThreshold * VelocityGrayFactor;

   ForceRecalculation();
}

//+------------------------------------------------------------------+
//| Update the velocity power with the O key (coloring only)         |
//+------------------------------------------------------------------+

void UpdateVelocityPower()
{
   // The gray level is a fraction of the threshold, so it needs no
   // rescaling here: the color index reads the new power directly.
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

   if(CurrentInputMode == INPUT_WAVELENGTH_DAMPING_RATIO)
   {
      text += "Mode      : Wavelength-DampingRatio\n";
   text += "\n";
      text += "Wavelength (W): " + DoubleToString(CurrentWavelength, 2) + "\n";
      text += "Damp Ratio (D): " + DoubleToString(CurrentDampingRatio, 3) + "\n";
      //text += "Mass      : " + DoubleToString(CurrentMass, 2) + "\n";
      //text += "Stiffness : " + DoubleToString(CurrentStiffness, 4) + "\n";
      //text += "Damping   : " + DoubleToString(CurrentDamping, 4) + "\n";
   }
   else if(CurrentInputMode == INPUT_NATURAL_FREQ_DAMPING_FACTOR)
   {
      text += "Mode      : NaturalFreq-DampingFactor\n";
   text += "\n";
      text += "Nat Freq (W)  : " + DoubleToString(CurrentNaturalFreq, 4) + " rad/bar\n";
      text += "React 1/W     : " + DoubleToString(1.0 / CurrentNaturalFreq, 2) + " bars\n";
      text += "Period 2pi/W  : " +
              DoubleToString(2.0 * M_PI / CurrentNaturalFreq, 2) + " bars\n";
      text += "Damp Ratio    : " + DoubleToString(CurrentDampingRatio, 3) + "\n";
      text += "Crit Ratio    : " +
              DoubleToString(Spring.CriticalDampingRatio(), 3) + "\n";
      text += "Damp Factor(D): " + DoubleToString(CurrentDampingFactor, 3) + "\n";
   }
   else
   {
      text += "Mode      : Mass-Stiffness-Damping\n";
   text += "\n";
      text += "Mass (M)      : " + DoubleToString(CurrentMass, 2) + "\n";
      text += "Stiffness (S) : " + DoubleToString(CurrentStiffness, 2) + "\n";
      text += "Damping (D)   : " + DoubleToString(CurrentDamping, 2) + "\n";
   }

   text += "\n";
   //text += "Position  : " + DoubleToString(Spring.Value(), _Digits) + "\n";
   text += "SpringPow (P) : " + DoubleToString(CurrentSpringPower, 2) + "\n";
   text += "Vel Power (O) : " + DoubleToString(VelocityPower, 2) + "\n";
   text += "\n";
   text += "Vel Thresh (V): " + DoubleToString(VelocityThreshold, 4) + "\n";
   text += "Vel Gray (L)  : " + DoubleToString(VelocityGrayLevel, 2) +
           " (" + DoubleToString(CurrentGrayPercent, 0) + "%)\n";
   text += "\n";
   text += "Velocity  : " + DoubleToString(Spring.Velocity(), 4) + "\n";
   text += "Vel^Power : " + DoubleToString(VelocityMapped(Spring.Velocity()), 4) + "\n";
   text += "\n";
   text += "------------------------------\n";

   if(CurrentInputMode == INPUT_WAVELENGTH_DAMPING_RATIO)
   {
      text += "W / N+W : Change Wavelength\n";
      text += "D / N+D : Change Damp Ratio\n";
   }
   else if(CurrentInputMode == INPUT_NATURAL_FREQ_DAMPING_FACTOR)
   {
      text += "W / N+W : Change Natural Freq\n";
      text += "D / N+D : Change Damp Factor\n";
   }
   else
   {
      text += "M / N+M : Change Mass\n";
      text += "D / N+D : Change Damping\n";
      text += "S / N+S : Change Stiffness\n";
   }

   text += "\n";
   text += "P / N+P : Change Spring Pow\n";
   text += "O / N+O : Change Vel Power\n";
   text += "\n";
   text += "V / N+V : Change Vel Thresh\n";
   text += "L / N+L : Change Vel Gray %\n";
   text += "Hold N to decrease\n";
   text += "------------------------------\n";
   text += "F / button : Save .set to Common\\" + PresetDisplayFolder() + "\n";
   text += "Preset     : " + (LastPresetFile == "" ? "not saved yet"
                                                : LastPresetFile);
   text += "Auto-load  : " + (InpAutoLoadPreset ? "ON" : "OFF");
   if(LoadedPresetFile != "")
      text += " -> " + LoadedPresetFile;

   Comment(text);
}

//+------------------------------------------------------------------+
//| Preset export (.set)                                             |
//|                                                                  |
//| The button and the F key write the current parameter values to   |
//| Common\Files\<PRESET_COMMON_SUBFOLDER>\<symbol>_<tf>_<ts>.set,   |
//| where <ts> is the local real time in seconds (Unix seconds).     |
//| Every save creates a new file, so old presets are never lost.    |
//|                                                                  |
//| The file is UTF-16 and uses the terminal's own .set layout       |
//| (Key=Value||Start||Step||Stop||N), so Inputs -> Load reads it    |
//| without any conversion. InpMode is saved as MODE_FIXED, so a     |
//| manually loaded preset runs without keyboard and without the     |
//| on-chart comment.                                                |
//+------------------------------------------------------------------+

long PresetTimestamp()
{
   //--- PRESET_USE_LOCAL_TIME is a compile-time switch, see the KEY MAP.
   long stamp = (PRESET_USE_LOCAL_TIME != 0)
      ? (long)TimeLocal()
      : (long)TimeCurrent();

   //--- Fall back to server time when the clock is not available yet.
   if(stamp <= 0)
      stamp = (long)TimeCurrent();

   return stamp;
}

//--- "PERIOD_H1" -> "H1"
string PresetTimeframeSuffix()
{
   string name   = EnumToString((ENUM_TIMEFRAMES)_Period);
   string prefix = "PERIOD_";

   if(StringFind(name, prefix) == 0)
      name = StringSubstr(name, StringLen(prefix));

   return name;
}

//--- Keep only characters that are safe in a file name.
string SanitizePresetName(const string source)
{
   string result = "";
   int    length = StringLen(source);

   for(int i = 0; i < length; i++)
   {
      ushort character = StringGetCharacter(source, i);

      bool allowed =
         (character >= '0' && character <= '9') ||
         (character >= 'A' && character <= 'Z') ||
         (character >= 'a' && character <= 'z') ||
         character == '_' || character == '-' ||
         character == '.' || character == '#';

      result += ShortToString(allowed ? character : (ushort)'_');
   }

   return result;
}

//--- Folder the preset is written to, relative to the Common data folder.
string PresetDisplayFolder()
{
   if(StringLen(PRESET_COMMON_SUBFOLDER) == 0)
      return "Files\\";

   return "Files\\" + PRESET_COMMON_SUBFOLDER + "\\";
}

//--- <symbol>_<chart timeframe>: prefix shared by every preset of this chart
string PresetFilePrefix()
{
   return SanitizePresetName(_Symbol) + "_" + PresetTimeframeSuffix();
}

//--- <symbol>_<chart timeframe>_<local real time in seconds>.set
string PresetFileName()
{
   return PresetFilePrefix() + "_" + IntegerToString(PresetTimestamp()) + ".set";
}

//--- Parses the stamp out of "<prefix>_<stamp>.set".
//--- Returns -1 when the name does not follow that pattern.
long PresetStampFromName(const string prefix, const string file_name)
{
   string lower_name   = file_name;
   string lower_prefix = prefix + "_";

   StringToLower(lower_name);
   StringToLower(lower_prefix);

   if(StringFind(lower_name, lower_prefix) != 0)
      return -1;

   //--- "<prefix>_" + at least one digit + ".set"
   if(StringLen(lower_name) <= StringLen(lower_prefix) + 4)
      return -1;

   if(StringSubstr(lower_name, StringLen(lower_name) - 4) != ".set")
      return -1;

   string digits = StringSubstr(
      lower_name,
      StringLen(lower_prefix),
      StringLen(lower_name) - StringLen(lower_prefix) - 4
   );

   for(int i = 0; i < StringLen(digits); i++)
   {
      ushort character = StringGetCharacter(digits, i);

      if(character < '0' || character > '9')
         return -1;
   }

   return StringToInteger(digits);
}

//--- 1.50000000 -> "1.5", 50.00000000 -> "50"
string PresetNumber(const double value)
{
   string text = DoubleToString(value, 8);
   int    dot  = StringFind(text, ".");

   if(dot < 0)
      return text;

   while(StringLen(text) > dot + 1 &&
         StringGetCharacter(text, StringLen(text) - 1) == (ushort)'0')
      text = StringSubstr(text, 0, StringLen(text) - 1);

   if(StringGetCharacter(text, StringLen(text) - 1) == (ushort)'.')
      text = StringSubstr(text, 0, StringLen(text) - 1);

   return text;
}

//--- "Key=Value||Start||Step||Stop||N", the terminal's .set layout.
void PresetWrite(const int handle,
                 const string key,
                 const string value,
                 const string step,
                 const string stop)
{
   FileWrite(handle, key + "=" + value + "||" + value + "||" +
                     step + "||" + stop + "||N");
}

//+------------------------------------------------------------------+
//| Write the current parameters as a .set file to Common\Files      |
//+------------------------------------------------------------------+

bool SavePresetToCommonFolder()
{
   //--- file_name is what the user sees, open_name is the sandbox path.
   string file_name = PresetFileName();
   string open_name = file_name;

   if(StringLen(PRESET_COMMON_SUBFOLDER) > 0)
   {
      FolderCreate(PRESET_COMMON_SUBFOLDER, FILE_COMMON);
      open_name = PRESET_COMMON_SUBFOLDER + "\\" + file_name;
   }

   int handle = FileOpen(
      open_name,
      FILE_WRITE | FILE_TXT | FILE_UNICODE | FILE_COMMON
   );

   //--- If the subfolder cannot be used, fall back to Common\Files itself.
   if(handle == INVALID_HANDLE && open_name != file_name)
   {
      handle = FileOpen(
         file_name,
         FILE_WRITE | FILE_TXT | FILE_UNICODE | FILE_COMMON
      );
   }

   if(handle == INVALID_HANDLE)
   {
      Print("MassSpringMA: cannot create preset ", PresetDisplayFolder(),
            file_name, " error=", GetLastError());

      LastPresetFile = "FAILED: " + file_name;
      return false;
   }

   FileWrite(handle, "; saved on " + TimeToString(PresetTimestamp(),
                                                 TIME_DATE | TIME_SECONDS));
   FileWrite(handle, "; this file contains input parameters for the "
                     "MassSpringMA custom indicator");
   FileWrite(handle, "; to use it, click Load in the context menu of the "
                     "Inputs tab");
   FileWrite(handle, "; InpMode is saved as MODE_FIXED: no keyboard, no comment");
   FileWrite(handle, ";");

   FileWrite(handle, "; === Data Source ===");
   PresetWrite(handle, "InpSource", IntegerToString((int)InpSource), "0", "1");
   PresetWrite(handle, "InpTimeframe", IntegerToString((int)InpTimeframe),
               "0", "1");
   PresetWrite(handle, "InpCandlePriceMode",
               IntegerToString((int)CurrentCandlePriceMode), "0", "1");

   FileWrite(handle, "; === Interaction ===");
   PresetWrite(handle, "InpMode", IntegerToString((int)MODE_FIXED), "0", "1");

   FileWrite(handle, "; === Parameter Mode ===");
   PresetWrite(handle, "InpInputMode", IntegerToString((int)CurrentInputMode),
               "0", "1");
   FileWrite(handle, "InpAutoLoadPreset=" + (InpAutoLoadPreset ? "true"
                                                              : "false") +
                     "||false||0||true||N");

   FileWrite(handle, "; === Mass Spring Parameters ===");
   PresetWrite(handle, "InpMass", PresetNumber(CurrentMass),
               "0.100000", "10.000000");
   PresetWrite(handle, "InpStiffness", PresetNumber(CurrentStiffness),
               "0.010000", "1.000000");
   PresetWrite(handle, "InpDamping", PresetNumber(CurrentDamping),
               "0.050000", "5.000000");

   FileWrite(handle, "; === Spring Force ===");
   PresetWrite(handle, "InpSpringPower", PresetNumber(CurrentSpringPower),
               "0.100000", "10.000000");

   FileWrite(handle, "; === Wavelength Parameters ===");
   PresetWrite(handle, "InpWavelength", PresetNumber(CurrentWavelength),
               "0.316228", "31.622777");
   PresetWrite(handle, "InpDampingRatio", PresetNumber(CurrentDampingRatio),
               "0.079057", "7.905694");

   FileWrite(handle, "; === Natural Frequency Parameters ===");
   PresetWrite(handle, "InpNaturalFreq", PresetNumber(CurrentNaturalFreq),
               "0.031623", "1.000000");
   PresetWrite(handle, "InpDampingFactor", PresetNumber(CurrentDampingFactor),
               "0.050000", "10.000000");

   FileWrite(handle, "; === Velocity Colors ===");
   PresetWrite(handle, "InpVelocityThreshold", PresetNumber(VelocityThreshold),
               "0.050000", "5.000000");
   PresetWrite(handle, "InpVelocityGrayPercent", PresetNumber(CurrentGrayPercent),
               "5.000000", "500.000000");
   PresetWrite(handle, "InpVelocityPower", PresetNumber(VelocityPower),
               "0.100000", "10.000000");

   FileWrite(handle, "; === Display ===");
   PresetWrite(handle, "InpWidth", IntegerToString(CurrentWidth), "1", "20");

   FileClose(handle);

   LastPresetFile = file_name;

   Print("MassSpringMA: preset saved to ",
         TerminalInfoString(TERMINAL_COMMONDATA_PATH), "\\",
         PresetDisplayFolder(), file_name);

   return true;
}

//+------------------------------------------------------------------+
//| Save-preset button (created in MODE_INTERACTIVE only)            |
//+------------------------------------------------------------------+

void CreatePresetButton()
{
   if(ObjectFind(0, PRESET_BUTTON_NAME) >= 0)
      ObjectDelete(0, PRESET_BUTTON_NAME);

   if(!ObjectCreate(0, PRESET_BUTTON_NAME, OBJ_BUTTON, 0, 0, 0))
   {
      Print("MassSpringMA: cannot create preset button, error=",
            GetLastError());
      return;
   }

   ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_XDISTANCE, 250);
   ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_YDISTANCE, 10);
   ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_XSIZE, 250);
   ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_YSIZE, 26);
   ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_FONTSIZE, 9);
   ObjectSetString(0, PRESET_BUTTON_NAME, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_COLOR, clrWhite);
   ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_BGCOLOR, clrTeal);
   ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_BORDER_COLOR, clrDimGray);
   ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_SELECTED, false);
   ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_STATE, false);
   ObjectSetString(0, PRESET_BUTTON_NAME, OBJPROP_TEXT, PRESET_BUTTON_TEXT);
}

//+------------------------------------------------------------------+
//| Clamp whatever parameter values are currently in effect          |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Grid search (InpGridSearch)                                      |
//|                                                                  |
//| The optimizer varies an index, not a value: each InpGrid* input   |
//| selects one slot of the matching GRID_* table. A negative index   |
//| keeps the value from the regular inputs, so a table only takes    |
//| part in the search when its index is inside the optimizer range.  |
//+------------------------------------------------------------------+

//--- Copy one table slot into value. Returns false when the index is
//--- negative (parameter not part of the grid). An index past the end is
//--- clamped to the last slot and reported, so a wrong optimizer range
//--- cannot silently produce a run with an undefined parameter.
bool GridPick(const double &table[], const int index, const string name, double &value)
{
   if(index < 0)
      return false;

   int count = ArraySize(table);

   if(count <= 0)
      return false;

   int slot = index;

   if(slot >= count)
   {
      Print("MassSpringMA: grid index ", index, " for ", name,
            " is out of range (0..", count - 1, "), clamped to the last slot");

      slot = count - 1;
   }

   value = table[slot];

   return true;
}

//--- One log line per table: index -> value. Single runs only, an
//--- optimizer pass would flood the log with thousands of copies.
void GridPrintTable(const double &table[], const string name)
{
   int count = ArraySize(table);

   if(count <= 0)
      return;

   string line = "MassSpringMA grid " + name + " [0.." +
                 IntegerToString(count - 1) + "] :";

   for(int i = 0; i < count; i++)
      line += " " + IntegerToString(i) + "=" + DoubleToString(table[i], 6);

   Print(line);
}

//--- One [grid] line of the CSV metadata: which slot was used and what it
//--- resolved to, so an optimizer report can be mapped back to values.
void GridWriteMeta(const int handle, const string name, const int index,
                   const int count, const double value)
{
   FileWriteString(handle, name + " = idx " + IntegerToString(index) +
                   " of " + IntegerToString(count) + " -> " +
                   DoubleToString(value, 8) + "\r\n");
}

//--- Resolve every grid index into the runtime parameters. Called once
//--- from OnInit, before the values are sanitised and handed to the spring.
void ApplyGridSearch()
{
   if(!InpGridSearch)
      return;

   if(InpAutoLoadPreset)
      Print("MassSpringMA: InpGridSearch is ON, preset auto-load is skipped");

   //--- Mode first: it decides which of the spring inputs are used.
   if(InpGridInputMode >= 0)
      CurrentInputMode = (ENUM_MASS_SPRING_INPUT)MathMin(2, InpGridInputMode);

   if(InpGridCandlePrice >= 0)
      CurrentCandlePriceMode =
         (ENUM_MASS_SPRING_CANDLE_PRICE)MathMin(1, InpGridCandlePrice);

   GridPick(GRID_MASS,             InpGridMass,            "mass",           CurrentMass);
   GridPick(GRID_STIFFNESS,        InpGridStiffness,       "stiffness",      CurrentStiffness);
   GridPick(GRID_DAMPING,          InpGridDamping,         "damping",        CurrentDamping);
   GridPick(GRID_WAVELENGTH,       InpGridWavelength,      "wavelength",     CurrentWavelength);
   GridPick(GRID_DAMPING_RATIO,    InpGridDampingRatio,    "damping_ratio",  CurrentDampingRatio);
   GridPick(GRID_NATURAL_FREQ,     InpGridNaturalFreq,     "natural_freq",   CurrentNaturalFreq);
   GridPick(GRID_DAMPING_FACTOR,   InpGridDampingFactor,   "damping_factor", CurrentDampingFactor);
   GridPick(GRID_SPRING_POWER,     InpGridSpringPower,     "spring_power",   CurrentSpringPower);
   GridPick(GRID_VEL_GRAY_PERCENT, InpGridVelGrayPercent,  "gray_percent",   CurrentGrayPercent);

   //--- The gate table is in price/bar, the threshold lives in the
   //--- |v|^power domain: threshold = (gate * scale)^power.
   double gate = 0.0;

   if(GridPick(GRID_VEL_GATE, InpGridVelGate, "velocity_gate", gate))
   {
      gate *= MathMax(InpGridVelGateScale, 0.0);

      VelocityThreshold = MathPow(MathMax(gate, 1e-12), VelocityPower);
   }

   //--- Index -> value map, so an optimizer report can be read back.
   if(!MQLInfoInteger(MQL_OPTIMIZATION))
   {
      GridPrintTable(GRID_MASS,             "mass");
      GridPrintTable(GRID_STIFFNESS,        "stiffness");
      GridPrintTable(GRID_DAMPING,          "damping");
      GridPrintTable(GRID_WAVELENGTH,       "wavelength");
      GridPrintTable(GRID_DAMPING_RATIO,    "damping_ratio");
      GridPrintTable(GRID_NATURAL_FREQ,     "natural_freq");
      GridPrintTable(GRID_DAMPING_FACTOR,   "damping_factor");
      GridPrintTable(GRID_SPRING_POWER,     "spring_power");
      GridPrintTable(GRID_VEL_GATE,         "velocity_gate");
      GridPrintTable(GRID_VEL_GRAY_PERCENT, "gray_percent");
   }
}

void SanitizeRuntimeParameters()
{
   CurrentMass         = MathMax(MIN_MASS, CurrentMass);
   CurrentStiffness    = MathMax(0.0, CurrentStiffness);
   CurrentDamping      = MathMax(0.0, CurrentDamping);

   CurrentWavelength   = MathMax(MIN_WAVELENGTH, CurrentWavelength);
   CurrentDampingRatio = MathMax(MIN_DRATIO, CurrentDampingRatio);

   CurrentNaturalFreq   = MathMin(MAX_NATURAL_FREQ,
                                  MathMax(MIN_NATURAL_FREQ, CurrentNaturalFreq));
   CurrentDampingFactor = MathMax(MIN_DFACTOR, CurrentDampingFactor);

   CurrentSpringPower  = MathMin(MAX_SPRING_POWER,
                                 MathMax(MIN_SPRING_POWER, CurrentSpringPower));

   VelocityThreshold  = MathMax(MIN_VELOCITY, VelocityThreshold);
   VelocityPower      = MathMin(MAX_VELOCITY_POWER,
                                MathMax(MIN_VELOCITY_POWER, VelocityPower));
   CurrentGrayPercent = MathMin(100.0, MathMax(0.0, CurrentGrayPercent));

   VelocityGrayFactor = CurrentGrayPercent / 100.0;
   VelocityGrayLevel  = VelocityThreshold * VelocityGrayFactor;
}

//+------------------------------------------------------------------+
//| Auto-load of the saved preset (InpAutoLoadPreset)                |
//|                                                                  |
//| The preset of the current symbol and chart timeframe is applied  |
//| on top of the inputs. Only the parameter values are taken from   |
//| the file: InpSource, InpTimeframe, InpCandlePriceMode and        |
//| InpMode always stay as the user set them.                        |
//+------------------------------------------------------------------+

//--- Applies one "Key=Value" pair. Returns false for a key we do not use.
bool ApplyPresetValue(const string key, const string value)
{
   if(key == "InpMass")
      CurrentMass = StringToDouble(value);
   else if(key == "InpStiffness")
      CurrentStiffness = StringToDouble(value);
   else if(key == "InpDamping")
      CurrentDamping = StringToDouble(value);
   else if(key == "InpWavelength")
      CurrentWavelength = StringToDouble(value);
   else if(key == "InpDampingRatio")
      CurrentDampingRatio = StringToDouble(value);
   else if(key == "InpSpringPower")
      CurrentSpringPower = StringToDouble(value);
   else if(key == "InpVelocityThreshold")
      VelocityThreshold = StringToDouble(value);
   else if(key == "InpVelocityGrayPercent")
      CurrentGrayPercent = StringToDouble(value);
   else if(key == "InpVelocityPower")
      VelocityPower = StringToDouble(value);
   else if(key == "InpNaturalFreq")
      CurrentNaturalFreq = StringToDouble(value);
   else if(key == "InpDampingFactor")
      CurrentDampingFactor = StringToDouble(value);
   else if(key == "InpInputMode")
   {
      int preset_mode = (int)StringToInteger(value);

      if(preset_mode == (int)INPUT_WAVELENGTH_DAMPING_RATIO)
         CurrentInputMode = INPUT_WAVELENGTH_DAMPING_RATIO;
      else if(preset_mode == (int)INPUT_NATURAL_FREQ_DAMPING_FACTOR)
         CurrentInputMode = INPUT_NATURAL_FREQ_DAMPING_FACTOR;
      else
         CurrentInputMode = INPUT_MASS_STIFFNESS_DAMPING;
   }
   else if(key == "InpWidth")
      CurrentWidth = (int)StringToInteger(value);
   else
      return false;

   return true;
}

//--- Reads one .set file. Everything after "||" is optimization metadata.
//--- Returns false when the file is missing or holds no usable key.
bool ReadPresetFile(const string file_name, const int encoding)
{
   int handle = FileOpen(
      file_name,
      FILE_READ | FILE_TXT | encoding | FILE_COMMON
   );

   if(handle == INVALID_HANDLE)
      return false;

   int applied = 0;

   while(!FileIsEnding(handle))
   {
      string line = FileReadString(handle);

      if(StringLen(line) == 0)
         continue;

      //--- ';' starts a comment line in a terminal .set file
      if(StringGetCharacter(line, 0) == (ushort)';')
         continue;

      int separator = StringFind(line, "=");

      if(separator <= 0)
         continue;

      string key   = StringSubstr(line, 0, separator);
      string value = StringSubstr(line, separator + 1);

      //--- "Value||Start||Step||Stop||Y": only Value matters here.
      int extra = StringFind(value, "||");

      if(extra >= 0)
         value = StringSubstr(value, 0, extra);

      StringTrimLeft(key);
      StringTrimRight(key);
      StringTrimLeft(value);
      StringTrimRight(value);

      if(ApplyPresetValue(key, value))
         applied++;
   }

   FileClose(handle);

   //--- A wrong-encoding read yields no usable key at all.
   return (applied > 0);
}

//--- Tries UTF-16 (terminal layout) first, then plain ANSI.
bool LoadPresetValues(const string file_name)
{
   if(!ReadPresetFile(file_name, FILE_UNICODE) &&
      !ReadPresetFile(file_name, FILE_ANSI))
      return false;

   SanitizeRuntimeParameters();

   return true;
}

//--- Searches one Common\\Files folder for the newest <prefix>_<stamp>.set.
//--- The highest stamp (local real time in seconds) wins.
bool FindNewestPreset(const string subfolder, string &file_name, long &stamp)
{
   string filter = PresetFilePrefix() + "_*.set";

   if(StringLen(subfolder) > 0)
      filter = subfolder + "\\" + filter;

   string found = "";

   long handle = FileFindFirst(filter, found, FILE_COMMON);

   if(handle == INVALID_HANDLE)
      return false;

   string prefix = PresetFilePrefix();
   bool   result = false;

   while(true)
   {
      long current = PresetStampFromName(prefix, found);

      //--- Only "<prefix>_<digits>.set" files count, the newest wins.
      if(current > stamp)
      {
         stamp     = current;
         file_name = (StringLen(subfolder) > 0)
                     ? subfolder + "\\" + found
                     : found;
         result = true;
      }

      if(!FileFindNext(handle, found))
         break;
   }

   FileFindClose(handle);

   return result;
}

//--- Replaces the parameter inputs with the newest saved preset.
//--- Returns false when no usable preset exists, so the caller can stay idle.
bool LoadPreset()
{
   string best  = "";
   long   stamp = -1;

   if(StringLen(PRESET_COMMON_SUBFOLDER) > 0)
      FindNewestPreset(PRESET_COMMON_SUBFOLDER, best, stamp);

   //--- Presets written directly into Common\\Files are considered too.
   FindNewestPreset("", best, stamp);

   if(best == "")
   {
      Print("MassSpringMA: no ", PresetFilePrefix(),
            "_<time>.set in Common\\", PresetDisplayFolder());

      return false;
   }

   if(!LoadPresetValues(best))
   {
      Print("MassSpringMA: preset ", best, " holds no usable value");

      return false;
   }

   LoadedPresetFile = best;

   Print("MassSpringMA: parameters loaded from Common\\",
         PresetDisplayFolder(), best);

   return true;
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
   //--- Plot line width is applied once the parameters are resolved.

   IndicatorSetString(
      INDICATOR_SHORTNAME,
      "Mass Spring MA"
   );

   //--- Runtime values start from the user inputs.
   CurrentInputMode   = InpInputMode;
   CurrentCandlePriceMode = InpCandlePriceMode;
   CurrentWidth       = InpWidth;
   CurrentGrayPercent = InpVelocityGrayPercent;

   CurrentMass      = MathMax(MIN_MASS, InpMass);
   CurrentStiffness = MathMax(0.0, InpStiffness);
   CurrentDamping   = MathMax(0.0, InpDamping);

   CurrentWavelength   = MathMax(MIN_WAVELENGTH, InpWavelength);
   CurrentDampingRatio = MathMax(MIN_DRATIO, InpDampingRatio);

   CurrentNaturalFreq   = MathMin(MAX_NATURAL_FREQ,
                                  MathMax(MIN_NATURAL_FREQ, InpNaturalFreq));
   CurrentDampingFactor = MathMax(MIN_DFACTOR, InpDampingFactor);

   CurrentSpringPower  = MathMin(MAX_SPRING_POWER,
                                 MathMax(MIN_SPRING_POWER, InpSpringPower));

   VelocityThreshold = MathMax(MIN_VELOCITY, InpVelocityThreshold);
   VelocityPower     = MathMin(MAX_VELOCITY_POWER,
                               MathMax(MIN_VELOCITY_POWER, InpVelocityPower));

   //--- InpAutoLoadPreset: the newest <symbol>_<tf>_<time>.set of the
   //--- Common folder replaces the parameter inputs. When auto-load is
   //--- on and no usable preset exists, the indicator stays idle:
   //--- no calculation and no drawing.
   if(InpAutoLoadPreset && !InpGridSearch && !LoadPreset())
   {
      PresetUnavailable = true;

      ArrayInitialize(Buffer, EMPTY_VALUE);
      ArrayInitialize(ColorBuffer, 0.0);

      //--- Nothing is plotted while the indicator is idle.
      PlotIndexSetInteger(0, PLOT_DRAW_TYPE, DRAW_NONE);

      Print("MassSpringMA: auto-load is ON and no usable ",
            PresetFilePrefix(), "_<time>.set was found in Common\\",
            PresetDisplayFolder(), " - indicator stays idle");

      return INIT_SUCCEEDED;
   }

   //--- Index grid (InpGridSearch): overrides the inputs above, so one
   //--- optimizer pass is exactly one grid point.
   ApplyGridSearch();

   SanitizeRuntimeParameters();

   if(CurrentInputMode == INPUT_WAVELENGTH_DAMPING_RATIO)
      Spring.Configure(CurrentWavelength, CurrentDampingRatio);
   else if(CurrentInputMode == INPUT_NATURAL_FREQ_DAMPING_FACTOR)
      Spring.ConfigureNatural(CurrentNaturalFreq, CurrentDampingFactor);
   else
      Spring.Configure(CurrentMass, CurrentStiffness, CurrentDamping);

   //--- Configure() keeps the current power, apply the resolved one.
   Spring.SetSpringPower(CurrentSpringPower);

   SyncRuntimeParameters();

   LastSourceTime = 0;
   TickBarTime    = 0;
   TickLastMsc    = 0;

   if(InpMode == MODE_INTERACTIVE)
      UpdateStatus();

   if(InpMode == MODE_INTERACTIVE)
      CreatePresetButton();

   if(InpExportCsv)
      Print("MassSpringMA: CSV export ON -> Common\\", PresetDisplayFolder(),
            ExportFileName());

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

   //--- Auto-load is on but no preset exists: the indicator is idle.
   if(PresetUnavailable)
      return;

   //--- Preset button: exists in MODE_INTERACTIVE only.
   if(id == CHARTEVENT_OBJECT_CLICK && sparam == PRESET_BUTTON_NAME)
   {
      ObjectSetInteger(0, PRESET_BUTTON_NAME, OBJPROP_STATE, false);

      SavePresetToCommonFolder();
      UpdateStatus();
      return;
   }

   int key = (int)lparam;

   //--- N pressed
   if(id == CHARTEVENT_KEYDOWN && key == KEY_DECREASE)
   {
      NPressed = true;
      UpdateStatus();
      return;
   }

   //--- N released
   if(id == CHARTEVENT_KEYUP && key == KEY_DECREASE)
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

   //--- K: save the current parameters as a .set preset
   if(key == KEY_SAVE_PRESET)
   {
      SavePresetToCommonFolder();
      UpdateStatus();
      return;
   }

   int change = NPressed ? -1 : 1;

   bool changed = true;

   switch(key)
   {
      case KEY_PARAM_MASS:
         if(CurrentInputMode != INPUT_MASS_STIFFNESS_DAMPING)
         {
            changed = false;
            break;
         }

         CurrentMass = MathMax(
            MIN_MASS,
            CurrentMass + change * MASS_STEP
         );
         break;

      case KEY_PARAM_DAMPING:
         if(CurrentInputMode == INPUT_WAVELENGTH_DAMPING_RATIO)
         {
            CurrentDampingRatio = MathMax(
               MIN_DRATIO,
               CurrentDampingRatio + change * DRATIO_STEP
            );
         }
         else if(CurrentInputMode == INPUT_NATURAL_FREQ_DAMPING_FACTOR)
         {
            CurrentDampingFactor = MathMax(
               MIN_DFACTOR,
               CurrentDampingFactor + change * DFACTOR_STEP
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

      case KEY_PARAM_STIFFNESS:
         if(CurrentInputMode != INPUT_MASS_STIFFNESS_DAMPING)
         {
            changed = false;
            break;
         }

         CurrentStiffness = MathMax(
            0.0,
            CurrentStiffness + change * STIFFNESS_STEP
         );
         break;

      case KEY_PARAM_WAVELENGTH:
         //--- W: wavelength in the wavelength mode, natural frequency
         //--- omega in the natural frequency mode.
         if(CurrentInputMode == INPUT_WAVELENGTH_DAMPING_RATIO)
         {
            CurrentWavelength = MathMax(
               MIN_WAVELENGTH,
               CurrentWavelength + change * WAVELENGTH_STEP
            );
         }
         else if(CurrentInputMode == INPUT_NATURAL_FREQ_DAMPING_FACTOR)
         {
            CurrentNaturalFreq = MathMin(
               MAX_NATURAL_FREQ,
               MathMax(
                  MIN_NATURAL_FREQ,
                  CurrentNaturalFreq + change * NATURAL_FREQ_STEP
               )
            );
         }
         else
         {
            changed = false;
            break;
         }
         break;

      case KEY_PARAM_SPRING_POWER:
         //--- Applies to both parameter modes.
         CurrentSpringPower = MathMin(
            MAX_SPRING_POWER,
            MathMax(
               MIN_SPRING_POWER,
               CurrentSpringPower + change * SPRING_POWER_STEP
            )
         );
         break;

      case KEY_VEL_POWER:
         VelocityPower = MathMin(
            MAX_VELOCITY_POWER,
            MathMax(
               MIN_VELOCITY_POWER,
               VelocityPower + change * VELOCITY_POWER_STEP
            )
         );
         break;

      case KEY_VEL_THRESHOLD:
         VelocityThreshold = MathMax(
            MIN_VELOCITY,
            VelocityThreshold + change * VelocityThresholdStep()
         );
         break;

      case KEY_VEL_GRAY:
         CurrentGrayPercent = MathMin(
            100.0,
            MathMax(
               0.0,
               CurrentGrayPercent + change * GRAY_PERCENT_STEP
            )
         );
         break;

      default:
         changed = false;
         break;
   }

   if(!changed)
      return;

   //--- Velocity mapping only changes the coloring, not the spring.
   if(key == KEY_VEL_POWER)
      UpdateVelocityPower();
   else if(key == KEY_VEL_THRESHOLD)
      UpdateVelocityThreshold();
   else if(key == KEY_VEL_GRAY)
      UpdateVelocityGray();
   else
      UpdateParameters();
}

//+------------------------------------------------------------------+
//| Deinitialization                                                 |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| CSV export (InpExportCsv)                                        |
//|                                                                  |
//| Captured in OnCalculate, written in OnDeinit. One file per run;   |
//| optimization is skipped on purpose (it would write one file per   |
//| pass). The colour column is the same index the chart draws.       |
//+------------------------------------------------------------------+

string ExportBase()
{
   if(ExportBaseFile == "")
      ExportBaseFile = "MSMA_buffers_" + PresetFilePrefix() + "_" +
                       IntegerToString(PresetTimestamp());

   return ExportBaseFile;
}

string ExportFileName()
{
   return ExportBase() + ".csv";
}

string ExportMetaName()
{
   return ExportBase() + ".txt";
}

void CaptureExport(const int rates_total,
                   const datetime &time[],
                   const double &open[],
                   const double &high[],
                   const double &low[],
                   const double &close[])
{
   if(!InpExportCsv || rates_total < 2)
      return;

   ArrayResize(ExportTime,   rates_total);
   ArrayResize(ExportOpen,   rates_total);
   ArrayResize(ExportHigh,   rates_total);
   ArrayResize(ExportLow,    rates_total);
   ArrayResize(ExportClose,  rates_total);
   ArrayResize(ExportSpring, rates_total);
   ArrayResize(ExportVelocity, rates_total);
   ArrayResize(ExportColor,  rates_total);

   int velocities = ArraySize(ExportVelocityChart);

   for(int i = 0; i < rates_total; i++)
   {
      ExportTime[i]     = time[i];
      ExportOpen[i]     = open[i];
      ExportHigh[i]     = high[i];
      ExportLow[i]      = low[i];
      ExportClose[i]    = close[i];
      ExportSpring[i]   = Buffer[i];
      ExportVelocity[i] = (i < velocities) ? ExportVelocityChart[i] : 0.0;
      ExportColor[i]    = ColorBuffer[i];
   }

   ExportBars  = rates_total;
   ExportReady = true;
}

//+------------------------------------------------------------------+
//| Sidecar metadata (written next to the CSV)                       |
//|                                                                  |
//| Everything that does not fit in the price/velocity table: which   |
//| build produced the file, how the tester was configured, the full  |
//| input list, the effective parameters, and buffer integrity.       |
//+------------------------------------------------------------------+

void ExportMetaTxt()
{
   string file_name = ExportMetaName();
   string open_name = file_name;

   if(StringLen(PRESET_COMMON_SUBFOLDER) > 0)
   {
      FolderCreate(PRESET_COMMON_SUBFOLDER, FILE_COMMON);
      open_name = PRESET_COMMON_SUBFOLDER + "\\" + file_name;
   }

   int handle = FileOpen(
      open_name,
      FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON
   );

   if(handle == INVALID_HANDLE && open_name != file_name)
   {
      handle = FileOpen(
         file_name,
         FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON
      );
   }

   if(handle == INVALID_HANDLE)
   {
      Print("MassSpringMA: cannot create ", PresetDisplayFolder(), file_name,
            " error=", GetLastError());
      return;
   }

   //--- Summary over the captured buffers.
   int gray = 0, blue = 0, orange = 0, empties = 0, invalid = 0;
   double vmin = 0.0, vmax = 0.0, gap_max = 0.0;
   bool   have_sample = false;

   for(int i = 0; i < ExportBars; i++)
   {
      int colour = (int)ExportColor[i];

      if(colour == COLOR_IDX_ORANGE)
         orange++;
      else if(colour == COLOR_IDX_BLUE)
         blue++;
      else
         gray++;

      bool spring_ok = (ExportSpring[i] != EMPTY_VALUE);

      if(!spring_ok)
         empties++;

      if(!MathIsValidNumber(ExportVelocity[i]) || !MathIsValidNumber(ExportSpring[i]))
      {
         invalid++;
         continue;
      }

      double speed = ExportVelocity[i];

      if(!have_sample)
      {
         vmin = speed;
         vmax = speed;
         have_sample = true;
      }
      else
      {
         if(speed < vmin)
            vmin = speed;
         if(speed > vmax)
            vmax = speed;
      }

      if(spring_ok)
      {
         double gap = MathAbs(ExportSpring[i] - ExportClose[i]);

         if(gap > gap_max)
            gap_max = gap;
      }
   }

   //--- Plot colours actually in use (the visual contract of the run).
   int colour_count = (int)PlotIndexGetInteger(0, PLOT_COLOR_INDEXES);
   string colours = "";

   for(int c = 0; c < colour_count; c++)
   {
      if(c > 0)
         colours += " ";
      colours += IntegerToString((int)PlotIndexGetInteger(0, PLOT_LINE_COLOR, c));
   }

   double pct = (ExportBars > 0) ? 100.0 / (double)ExportBars : 0.0;

   FileWriteString(handle, "MassSpringMA export metadata\r\n");
   FileWriteString(handle, "companion_csv  = " + ExportFileName() + "\r\n");
   FileWriteString(handle, "\r\n[build]\r\n");
   FileWriteString(handle, "compiled_at    = " +
                   TimeToString(__DATETIME__, TIME_DATE | TIME_SECONDS) +
                   "  mqlbuild=" + IntegerToString(__MQLBUILD__) + "\r\n");
   FileWriteString(handle, "terminal_build = " +
                   IntegerToString((int)TerminalInfoInteger(TERMINAL_BUILD)) +
                   "  x64=" +
                   IntegerToString((int)TerminalInfoInteger(TERMINAL_X64)) + "\r\n");
   FileWriteString(handle, "run_mode       = " +
                   (MQLInfoInteger(MQL_TESTER) ? "tester" : "live chart") +
                   "  visual=" + (MQLInfoInteger(MQL_VISUAL_MODE) ? "yes" : "no") +
                   "  optimization=" + (MQLInfoInteger(MQL_OPTIMIZATION) ? "yes" : "no") +
                   "\r\n");
   FileWriteString(handle, "written_at     = " +
                   TimeToString(TimeLocal(), TIME_DATE | TIME_MINUTES | TIME_SECONDS) +
                   "  server=" +
                   TimeToString(TimeCurrent(), TIME_DATE | TIME_MINUTES | TIME_SECONDS) +
                   "\r\n");

   FileWriteString(handle, "\r\n[chart]\r\n");
   FileWriteString(handle, "symbol         = " + _Symbol + "\r\n");
   FileWriteString(handle, "timeframe      = " + PresetTimeframeSuffix() +
                   " (period=" + IntegerToString(Period()) + " min)\r\n");
   FileWriteString(handle, "digits, point  = " + IntegerToString(_Digits) + ", " +
                   DoubleToString(_Point, 8) + "\r\n");
   FileWriteString(handle, "bars_exported  = " + IntegerToString(ExportBars) + "\r\n");
   FileWriteString(handle, "first_bar      = " +
                   TimeToString(ExportTime[ExportBars - 1], TIME_DATE | TIME_SECONDS) +
                   "\r\n");
   FileWriteString(handle, "last_bar       = " +
                   TimeToString(ExportTime[0], TIME_DATE | TIME_SECONDS) + "\r\n");

   //--- Inputs exactly as the run used them, so the file is self-describing.
   FileWriteString(handle, "\r\n[inputs]\r\n");
   FileWriteString(handle, "InpSource            = " + IntegerToString((int)InpSource) + "\r\n");
   FileWriteString(handle, "InpTimeframe         = " + IntegerToString((int)InpTimeframe) + "\r\n");
   FileWriteString(handle, "InpCandlePriceMode   = " + IntegerToString((int)InpCandlePriceMode) + "\r\n");
   FileWriteString(handle, "InpMode              = " + IntegerToString((int)InpMode) + "\r\n");
   FileWriteString(handle, "InpInputMode         = " + IntegerToString((int)InpInputMode) + "\r\n");
   FileWriteString(handle, "InpAutoLoadPreset    = " + (InpAutoLoadPreset ? "true" : "false") + "\r\n");
   FileWriteString(handle, "InpMass              = " + DoubleToString(InpMass, 8) + "\r\n");
   FileWriteString(handle, "InpStiffness         = " + DoubleToString(InpStiffness, 8) + "\r\n");
   FileWriteString(handle, "InpDamping           = " + DoubleToString(InpDamping, 8) + "\r\n");
   FileWriteString(handle, "InpWavelength        = " + DoubleToString(InpWavelength, 8) + "\r\n");
   FileWriteString(handle, "InpDampingRatio      = " + DoubleToString(InpDampingRatio, 8) + "\r\n");
   FileWriteString(handle, "InpNaturalFreq       = " + DoubleToString(InpNaturalFreq, 8) + "\r\n");
   FileWriteString(handle, "InpDampingFactor     = " + DoubleToString(InpDampingFactor, 8) + "\r\n");
   FileWriteString(handle, "InpSpringPower       = " + DoubleToString(InpSpringPower, 8) + "\r\n");
   FileWriteString(handle, "InpVelocityThreshold = " + DoubleToString(InpVelocityThreshold, 8) + "\r\n");
   FileWriteString(handle, "InpVelocityGrayPercent = " + DoubleToString(InpVelocityGrayPercent, 4) + "\r\n");
   FileWriteString(handle, "InpVelocityPower     = " + DoubleToString(InpVelocityPower, 8) + "\r\n");
   FileWriteString(handle, "InpWidth             = " + IntegerToString(InpWidth) + "\r\n");
   FileWriteString(handle, "InpExportCsv         = " + (InpExportCsv ? "true" : "false") + "\r\n");
   FileWriteString(handle, "loaded_preset        = " +
                   (LoadedPresetFile == "" ? "(inputs)" : LoadedPresetFile) + "\r\n");

   //--- Effective values (after preset load and sanitising).
   //--- Index grid (InpGridSearch): which slot each parameter came from.
   FileWriteString(handle, "\r\n[grid]\r\n");
   FileWriteString(handle, "grid_search          = " +
                   (InpGridSearch ? "true" : "false") + "\r\n");
   FileWriteString(handle, "gate_scale           = " +
                   DoubleToString(InpGridVelGateScale, 8) + "\r\n");
   GridWriteMeta(handle, "input_mode",     InpGridInputMode,    3, (double)CurrentInputMode);
   GridWriteMeta(handle, "candle_price",   InpGridCandlePrice,  2, (double)CurrentCandlePriceMode);
   GridWriteMeta(handle, "mass",           InpGridMass,           ArraySize(GRID_MASS),             CurrentMass);
   GridWriteMeta(handle, "stiffness",      InpGridStiffness,      ArraySize(GRID_STIFFNESS),        CurrentStiffness);
   GridWriteMeta(handle, "damping",        InpGridDamping,        ArraySize(GRID_DAMPING),          CurrentDamping);
   GridWriteMeta(handle, "wavelength",     InpGridWavelength,     ArraySize(GRID_WAVELENGTH),       CurrentWavelength);
   GridWriteMeta(handle, "damping_ratio",  InpGridDampingRatio,   ArraySize(GRID_DAMPING_RATIO),    CurrentDampingRatio);
   GridWriteMeta(handle, "natural_freq",   InpGridNaturalFreq,    ArraySize(GRID_NATURAL_FREQ),     CurrentNaturalFreq);
   GridWriteMeta(handle, "damping_factor", InpGridDampingFactor,  ArraySize(GRID_DAMPING_FACTOR),   CurrentDampingFactor);
   GridWriteMeta(handle, "spring_power",   InpGridSpringPower,    ArraySize(GRID_SPRING_POWER),     CurrentSpringPower);
   GridWriteMeta(handle, "velocity_gate",  InpGridVelGate,        ArraySize(GRID_VEL_GATE),
                 MathPow(VelocityThreshold, 1.0 / VelocityPower));
   GridWriteMeta(handle, "gray_percent",   InpGridVelGrayPercent, ArraySize(GRID_VEL_GRAY_PERCENT), CurrentGrayPercent);

   FileWriteString(handle, "\r\n[effective]\r\n");
   FileWriteString(handle, "mass                 = " + DoubleToString(CurrentMass, 8) + "\r\n");
   FileWriteString(handle, "stiffness            = " + DoubleToString(CurrentStiffness, 8) + "\r\n");
   FileWriteString(handle, "damping              = " + DoubleToString(CurrentDamping, 8) + "\r\n");
   FileWriteString(handle, "natural_freq         = " + DoubleToString(CurrentNaturalFreq, 8) +
                   "   (reaction " + DoubleToString(1.0 / CurrentNaturalFreq, 3) + " bars)\r\n");
   FileWriteString(handle, "natural_period       = " +
                   DoubleToString(2.0 * M_PI / CurrentNaturalFreq, 3) + " bars\r\n");
   FileWriteString(handle, "damping_ratio        = " + DoubleToString(CurrentDampingRatio, 8) + "\r\n");
   FileWriteString(handle, "crit_damping_ratio   = " +
                   DoubleToString(Spring.CriticalDampingRatio(), 8) + "\r\n");
   FileWriteString(handle, "damping_factor       = " + DoubleToString(CurrentDampingFactor, 8) + "\r\n");
   FileWriteString(handle, "spring_power         = " + DoubleToString(CurrentSpringPower, 8) + "\r\n");
   FileWriteString(handle, "velocity_threshold   = " + DoubleToString(VelocityThreshold, 8) + "\r\n");
   FileWriteString(handle, "velocity_power       = " + DoubleToString(VelocityPower, 8) + "\r\n");
   FileWriteString(handle, "velocity_gate        = " +
                   DoubleToString(MathPow(VelocityThreshold, 1.0 / VelocityPower), 8) +
                   " price/bar   (threshold^(1/power))\r\n");
   FileWriteString(handle, "gray_level           = " + DoubleToString(VelocityGrayLevel, 8) + "\r\n");
   FileWriteString(handle, "candle_price_mode    = " +
                   IntegerToString((int)CurrentCandlePriceMode) +
                   "   (0 wick, 1 threepoint)\r\n");
   FileWriteString(handle, "width                = " + IntegerToString(CurrentWidth) + "\r\n");
   FileWriteString(handle, "plot_colours         = " + colours + "   (index " +
                   "0=gray 1=blue 2=orange)\r\n");

   //--- Buffer integrity: catches diverged or partially filled buffers.
   FileWriteString(handle, "\r\n[buffers]\r\n");
   FileWriteString(handle, "orange_bars          = " + IntegerToString(orange) +
                   "  (" + DoubleToString(orange * pct, 2) + "%)\r\n");
   FileWriteString(handle, "gray_bars            = " + IntegerToString(gray) +
                   "  (" + DoubleToString(gray * pct, 2) + "%)\r\n");
   FileWriteString(handle, "blue_bars            = " + IntegerToString(blue) +
                   "  (" + DoubleToString(blue * pct, 2) + "%)\r\n");
   FileWriteString(handle, "empty_spring_bars    = " + IntegerToString(empties) + "\r\n");
   FileWriteString(handle, "invalid_numbers      = " + IntegerToString(invalid) + "\r\n");
   FileWriteString(handle, "velocity_min         = " + DoubleToString(vmin, 8) + "\r\n");
   FileWriteString(handle, "velocity_max         = " + DoubleToString(vmax, 8) + "\r\n");
   FileWriteString(handle, "max_abs_spring_close = " + DoubleToString(gap_max, 8) +
                   " price  (" + DoubleToString(gap_max / _Point, 1) + " points)");
   FileWriteString(handle, "   <- large values mean the spring diverged\r\n");

   FileWriteString(handle, "\r\n[legend]\r\n");
   FileWriteString(handle, "csv_columns = time,open,high,low,close,spring,velocity,vel_mapped,color\r\n");
   FileWriteString(handle, "color       = 0 gray, 1 blue, 2 orange\r\n");
   FileWriteString(handle, "orange      = |velocity|^velocity_power >= velocity_threshold\r\n");
   FileWriteString(handle, "gray        = between gray_level and velocity_threshold\r\n");
   FileWriteString(handle, "blue        = below gray_level\r\n");

   FileClose(handle);

   Print("MassSpringMA: metadata exported to Common\\",
         PresetDisplayFolder(), file_name);
}

//+------------------------------------------------------------------+
//| CSV export                                                       |
//|                                                                  |
//| Header is written once, rows are appended for bars not yet        |
//| written. Tester agents do not reliably call OnDeinit (they close  |
//| the connection first), so the file is flushed during the run as   |
//| well - a stopped or killed test still leaves a valid CSV.         |
//+------------------------------------------------------------------+

bool ExportCsv(const bool final_pass = false)
{
   if(!InpExportCsv || !ExportReady || ExportBars < 2)
      return false;

   if(MQLInfoInteger(MQL_OPTIMIZATION))
   {
      if(final_pass)
         Print("MassSpringMA: CSV export skipped during optimization",
               " (it would write one file per pass)");

      return false;
   }

   string file_name = ExportFileName();
   string open_name = file_name;

   if(StringLen(PRESET_COMMON_SUBFOLDER) > 0)
   {
      FolderCreate(PRESET_COMMON_SUBFOLDER, FILE_COMMON);
      open_name = PRESET_COMMON_SUBFOLDER + "\\" + file_name;
   }

   bool fresh = !FileIsExist(open_name, FILE_COMMON);

   int handle = FileOpen(
      open_name,
      FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON
   );

   if(handle == INVALID_HANDLE && open_name != file_name)
   {
      open_name = file_name;
      fresh     = !FileIsExist(open_name, FILE_COMMON);

      handle = FileOpen(
         open_name,
         FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON
      );
   }

   if(handle == INVALID_HANDLE)
   {
      Print("MassSpringMA: cannot open ", PresetDisplayFolder(), file_name,
            " error=", GetLastError());
      return false;
   }

   if(!fresh)
      FileSeek(handle, 0, SEEK_END);

   //--- Plain CSV: one header row, then one row per bar. FileWrite appends
   //--- the line break itself in text mode, so no manual CRLF is needed.
   //--- Everything that is not a table column lives in the companion .txt.
   if(fresh)
      FileWrite(handle, "time,open,high,low,close,spring,velocity,vel_mapped,color");

   int appended = 0;

   for(int i = ExportBars - 1; i >= 0; i--)
   {
      if(ExportLastStamp != 0 && ExportTime[i] <= ExportLastStamp)
         continue;

      string spring = (ExportSpring[i] == EMPTY_VALUE)
                      ? ""
                      : DoubleToString(ExportSpring[i], _Digits);

      FileWrite(handle,
         TimeToString(ExportTime[i], TIME_DATE | TIME_SECONDS) + "," +
         DoubleToString(ExportOpen[i],  _Digits) + "," +
         DoubleToString(ExportHigh[i],  _Digits) + "," +
         DoubleToString(ExportLow[i],   _Digits) + "," +
         DoubleToString(ExportClose[i], _Digits) + "," +
         spring + "," +
         DoubleToString(ExportVelocity[i], 6) + "," +
         DoubleToString(VelocityMapped(ExportVelocity[i]), 8) + "," +
         IntegerToString((int)ExportColor[i]));

      ExportLastStamp = ExportTime[i];
      appended++;
   }

   FileClose(handle);

   ExportFlushedBars = ExportBars;

   //--- The sidecar is rewritten on every flush, so it exists even when the
   //--- tester kills the agent without calling OnDeinit.
   ExportMetaTxt();

   if(final_pass)
      Print("MassSpringMA: exported ", ExportBars, " bars (+", appended,
            " appended now) to Common\\", PresetDisplayFolder(), file_name);

   return true;
}
void OnDeinit(const int reason)
{
   ObjectDelete(0, PRESET_BUTTON_NAME);

   Comment("");

   ExportCsv(true);
}

//+------------------------------------------------------------------+
//| Candle Price                                                     |
//|                                                                  |
//| WICK      : (close + high) / 2 on an up bar,                     |
//|             (close + low)  / 2 on a down bar (original logic).   |
//| THREEPOINT: high, low or (high+low)/2, whichever is closest to   |
//|             the spring value already calculated (the moving      |
//| average before this candle is applied).                          |
//|                                                                  |
//| InpCandlePriceMode is used by SOURCE_CANDLE only.                |
//+------------------------------------------------------------------+

double GetWickPrice(const MqlRates &candle)
{
   if(candle.close >= candle.open)
      return (candle.close + candle.high) / 2.0;

   return (candle.close + candle.low) / 2.0;
}

double GetCandlePrice(const MqlRates &candle, const double reference)
{
   if(CurrentCandlePriceMode != CANDLE_PRICE_THREEPOINT)
      return GetWickPrice(candle);

   //--- No moving average yet (first bar): keep the wick definition.
   if(!MathIsValidNumber(reference) || reference <= 0.0)
      return GetWickPrice(candle);

   double mid  = (candle.high + candle.low) / 2.0;
   double best = MathAbs(mid - reference);

   //--- Ties keep the earlier candidate: mid, then high, then low.
   double price = mid;

   double distance = MathAbs(candle.high - reference);

   if(distance < best)
   {
      best  = distance;
      price = candle.high;
   }

   distance = MathAbs(candle.low - reference);

   if(distance < best)
      price = candle.low;

   return price;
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
   double speed = VelocityMapped(velocity);

   if(speed >= VelocityThreshold)
      return COLOR_IDX_ORANGE;

   if(speed < VelocityGrayLevel)
      return COLOR_IDX_GRAY;

   return COLOR_IDX_BLUE;
}

//+------------------------------------------------------------------+
//| Advance the spring by dt source-bar units                        |
//|                                                                  |
//| dt is split into sub-steps so that a large tick gap cannot make  |
//| the explicit integrator diverge. Total applied time is preserved.|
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
//| Rebuild the spring chain over completed source bars (tick mode)  |
//|                                                                  |
//| The chain uses one dt = 1.0 step per completed bar, exactly like |
//| SOURCE_CANDLE, so both modes agree at every bar boundary.        |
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
      //--- Tick mode always uses the wick definition.
      double price = GetWickPrice(source[i]);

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

         if(InpExportCsv)
         {
            if(ArraySize(ExportVelocityChart) != rates_total)
               ArrayResize(ExportVelocityChart, rates_total);

            ExportVelocityChart[i] = spring_speed[shift];
         }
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
   //--- Auto-load is on but no preset exists: nothing to calculate.
   if(PresetUnavailable)
      return 0;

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

      if(InpExportCsv && ArraySize(ExportVelocityChart) > 0)
         ExportVelocityChart[0] = Spring.Velocity();

      if(InpMode == MODE_INTERACTIVE)
         UpdateStatus();

      if(InpExportCsv)
      {
         CaptureExport(rates_total, time, open, high, low, close);

         //--- Tester agents may never reach OnDeinit: flush as we go.
         if(ExportBars - ExportFlushedBars >= EXPORT_FLUSH_BARS)
            ExportCsv(false);
      }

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
      //--- The reference is the moving average before this candle,
      //--- i.e. the value calculated on the previous (older) candle.
      double price = GetCandlePrice(source[i], Spring.Value());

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

   //--- When the source timeframe is the chart timeframe the source
   //--- bar index IS the chart bar index, so the iBarShift() lookup is
   //--- skipped. This loop runs once per bar over the whole history and
   //--- dominates the cost of an optimization pass.
   bool same_timeframe = (source_tf == PERIOD_CURRENT);

   for(int i = rates_total - 1; i >= 0; i--)
   {
      int shift = same_timeframe
                  ? i
                  : iBarShift(_Symbol, source_tf, time[i], false);

      if(shift >= 0 && shift < copied)
      {
         Buffer[i]      = spring_values[shift];
         ColorBuffer[i] = (double)VelocityColorIndex(spring_speed[shift]);

         if(InpExportCsv)
         {
            if(ArraySize(ExportVelocityChart) != rates_total)
               ArrayResize(ExportVelocityChart, rates_total);

            ExportVelocityChart[i] = spring_speed[shift];
         }
      }
   }

   if(InpMode == MODE_INTERACTIVE)
      UpdateStatus();

   if(InpExportCsv)
   {
      CaptureExport(rates_total, time, open, high, low, close);

      //--- Tester agents may never reach OnDeinit: flush as we go.
      if(ExportBars - ExportFlushedBars >= EXPORT_FLUSH_BARS)
         ExportCsv(false);
   }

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

Damping factor (delta = zeta / zeta*):
The discrete integrator is critically damped at zeta* = 1 - omega/2
(omega in rad/bar, one bar step), not at zeta = 1. With
InpInputMode = NaturalFreq-DampingFactor:

Profile        delta   Behaviour
Impulse        0.5-0.7 overshoots, large velocity on a single bar
Baseline       ~1.0    no overshoot, fastest monotone response
Centreline     1.2-2.0 laggy but never overshoots a reversal

delta is scale free: price level cancels, so the same delta means the
same shape on any symbol. Only omega is timeframe dependent.

*/
