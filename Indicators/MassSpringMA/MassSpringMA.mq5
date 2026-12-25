//+------------------------------------------------------------------+
//|                                                 MassSpringMA.mq5 |
//|                                  Copyright 2026, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.20"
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
   INPUT_WAVELENGTH_DAMPING_RATIO   // Wavelength-DampingRatio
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
input double InpDampingRatio = 0.79056941504209;   // Damping ratio (only positive)

input group "=== Spring Force ==="

input double InpSpringPower = 1.0;   // Spring power (force ~ distance^power, 1 = linear)

input group "=== Velocity Colors ==="

input double InpVelocityThreshold   = 0.50;   // Velocity threshold on |v|^power (only positive)
input double InpVelocityGrayPercent = 50.0;   // Gray threshold (% of velocity threshold)
input double InpVelocityPower       = 1.0;    // Velocity power for threshold mapping (1 = linear)

input group "=== Display ==="

input int   InpWidth = 2;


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
#define SPRING_POWER_STEP 0.1

#define MIN_MASS       0.1
#define MIN_VELOCITY   0.0
#define MIN_VELOCITY_POWER 0.1
#define MAX_VELOCITY_POWER 10.0

#define MIN_WAVELENGTH 1.0    // keeps the explicit integrator stable
#define MIN_DRATIO     0.0
#define MIN_SPRING_POWER 0.1
#define MAX_SPRING_POWER 10.0

//--- Integrator limits (tick mode).
//    A single sub-step never exceeds SPRING_MAX_SUBSTEP of a source bar,
//    and a tick gap never advances the spring more than SPRING_MAX_GAP.
#define SPRING_MAX_SUBSTEP 0.25
#define SPRING_MAX_GAP     4.0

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

//--- Runtime copies of the inputs the code reads directly. They equal the
//--- user inputs unless InpAutoLoadPreset replaced them with a preset.
ENUM_MASS_SPRING_INPUT CurrentInputMode   = INPUT_MASS_STIFFNESS_DAMPING;
int                    CurrentWidth       = 2;
double                 CurrentGrayPercent = 50.0;

//--- Name of the preset applied in OnInit ("" = inputs were used)
string LoadedPresetFile = "";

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
   text += "SpringPow : " + DoubleToString(CurrentSpringPower, 2) + "\n";
   text += "Velocity  : " + DoubleToString(Spring.Velocity(), 4) + "\n";
   text += "Vel Power : " + DoubleToString(VelocityPower, 2) + "\n";
   text += "Vel^Power : " + DoubleToString(VelocityMapped(Spring.Velocity()), 4) + "\n";
   //text += "\n";
   text += "Vel Thresh: " + DoubleToString(VelocityThreshold, 4) + "\n";
   text += "Vel Gray  : " + DoubleToString(VelocityGrayLevel, 2) +
           " (" + DoubleToString(CurrentGrayPercent, 0) + "%)\n";
   text += "\n";
   text += "------------------------------\n";

   if(CurrentInputMode == INPUT_WAVELENGTH_DAMPING_RATIO)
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

   text += "P / N+P : Change Spring Pow\n";
   text += "V / N+V : Change Vel Thresh\n";
   text += "L / N+L : Change Vel Gray %\n";
   text += "O / N+O : Change Vel Power\n";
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
//| Common\Files\<PRESET_COMMON_SUBFOLDER>\<symbol>_<tf>.set. There  |
//| is one file per symbol and chart timeframe and every save        |
//| overwrites it, so the file name never grows.                     |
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

//--- <symbol>_<chart timeframe>.set
string PresetFileName()
{
   return SanitizePresetName(_Symbol) + "_" +
          PresetTimeframeSuffix() + ".set";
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
               IntegerToString((int)InpCandlePriceMode), "0", "1");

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

void SanitizeRuntimeParameters()
{
   CurrentMass         = MathMax(MIN_MASS, CurrentMass);
   CurrentStiffness    = MathMax(0.0, CurrentStiffness);
   CurrentDamping      = MathMax(0.0, CurrentDamping);

   CurrentWavelength   = MathMax(MIN_WAVELENGTH, CurrentWavelength);
   CurrentDampingRatio = MathMax(MIN_DRATIO, CurrentDampingRatio);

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
   else if(key == "InpInputMode")
   {
      if((int)StringToInteger(value) == (int)INPUT_WAVELENGTH_DAMPING_RATIO)
         CurrentInputMode = INPUT_WAVELENGTH_DAMPING_RATIO;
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

//--- Replaces the parameter inputs with the saved preset, if there is one.
void LoadPreset()
{
   string file_name = PresetFileName();
   string loaded    = "";

   if(StringLen(PRESET_COMMON_SUBFOLDER) > 0 &&
      LoadPresetValues(PRESET_COMMON_SUBFOLDER + "\\" + file_name))
      loaded = PRESET_COMMON_SUBFOLDER + "\\" + file_name;
   else if(LoadPresetValues(file_name))
      loaded = file_name;

   if(loaded == "")
   {
      Print("MassSpringMA: no ", file_name, " in Common\\",
            PresetDisplayFolder(), " - using input values");
      return;
   }

   LoadedPresetFile = loaded;

   Print("MassSpringMA: parameters loaded from Common\\",
         PresetDisplayFolder(), loaded);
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
   CurrentWidth       = InpWidth;
   CurrentGrayPercent = InpVelocityGrayPercent;

   CurrentMass      = MathMax(MIN_MASS, InpMass);
   CurrentStiffness = MathMax(0.0, InpStiffness);
   CurrentDamping   = MathMax(0.0, InpDamping);

   CurrentWavelength   = MathMax(MIN_WAVELENGTH, InpWavelength);
   CurrentDampingRatio = MathMax(MIN_DRATIO, InpDampingRatio);

   CurrentSpringPower  = MathMin(MAX_SPRING_POWER,
                                 MathMax(MIN_SPRING_POWER, InpSpringPower));

   VelocityThreshold = MathMax(MIN_VELOCITY, InpVelocityThreshold);
   VelocityPower     = MathMin(MAX_VELOCITY_POWER,
                               MathMax(MIN_VELOCITY_POWER, InpVelocityPower));

   //--- InpAutoLoadPreset: the <symbol>_<tf>.set of the Common
   //--- folder replaces the parameter inputs. When no preset is
   //--- found, the input values stay in effect.
   if(InpAutoLoadPreset)
      LoadPreset();

   SanitizeRuntimeParameters();

   if(CurrentInputMode == INPUT_WAVELENGTH_DAMPING_RATIO)
      Spring.Configure(CurrentWavelength, CurrentDampingRatio);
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
         if(CurrentInputMode != INPUT_WAVELENGTH_DAMPING_RATIO)
         {
            changed = false;
            break;
         }

         CurrentWavelength = MathMax(
            MIN_WAVELENGTH,
            CurrentWavelength + change * WAVELENGTH_STEP
         );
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

void OnDeinit(const int reason)
{
   ObjectDelete(0, PRESET_BUTTON_NAME);

   Comment("");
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
   if(InpCandlePriceMode != CANDLE_PRICE_THREEPOINT)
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
