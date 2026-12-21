
//+------------------------------------------------------------------+
//|                                            PID_MovingAverage.mq5 |
//+------------------------------------------------------------------+
#property copyright "PID Moving Average"
#property version   "1.40"
#property strict

#property indicator_chart_window
#property indicator_buffers 4
#property indicator_plots   1

#property indicator_label1  "PID MA"
#property indicator_type1   DRAW_COLOR_LINE
#property indicator_color1  clrDarkGray,clrDodgerBlue,clrDarkOrange
#property indicator_width1  2

#include <PIDMovingAverage.mqh>

//--- Coloring modes
enum ENUM_PID_COLOR_MODE
{
   PID_COLOR_SATURATION = 0,
   PID_COLOR_INTEGRAL_LEVEL = 1
};

//--- Initial parameters
input int InpP = 10; // Proportional
input int InpI = 0;  // Integral
input int InpD = 0;  // Derivative

input double InpMaxIntegral = 1.0;

//--- Coloring
input ENUM_PID_COLOR_MODE InpColorMode = PID_COLOR_SATURATION;
input double InpIntegralColorThreshold = 50.0; // Integral threshold (%)

//--- Indicator buffers
double PIDBuffer[];
double ColorBuffer[];
double CurrentErrorBuffer[];
double IntegralLevelBuffer[];

//--- PID instance
CPIDMovingAverage PID;

//--- Runtime parameters
int CurrentP;
int CurrentI;
int CurrentD;
double CurrentMaxIntegral;

//--- Last processed M1 candle
datetime LastProcessedTime = 0;

//--- Keyboard state
bool NPressed = false;


//+------------------------------------------------------------------+
//| Update PID parameters                                            |
//+------------------------------------------------------------------+
void UpdatePID()
{
   PID.SetGains(
      CurrentP * 0.001,
      CurrentI * 0.0001,
      CurrentD * 0.1
   );

   PID.SetMaxIntegral(CurrentMaxIntegral * 10.0);

   UpdateStatus();
}


//+------------------------------------------------------------------+
//| Determine line color                                             |
//+------------------------------------------------------------------+
double GetColorIndex()
{
   //--- Mode 0: Saturation-based coloring
   if(InpColorMode == PID_COLOR_SATURATION)
   {
      switch(PID.GetSaturationState())
      {
         case PID_SATURATION_POSITIVE:
            return 1.0; // Blue

         case PID_SATURATION_NEGATIVE:
            return 2.0; // Orange

         default:
            return 0.0; // Gray
      }
   }

   //--- Mode 1: Integral-level-based coloring
   double level = PID.GetIntegralLevel();

   double threshold = MathMax(
      0.0,
      MathMin(100.0, InpIntegralColorThreshold)
   );

   if(level < threshold)
      return 0.0; // Gray

   if(level < 100.0)
      return 2.0; // Orange

   return 1.0;    // Blue
}


//+------------------------------------------------------------------+
//| Store PID internal values in indicator buffers                   |
//+------------------------------------------------------------------+
void StorePIDState(const int index)
{
   CurrentErrorBuffer[index] = PID.GetCurrentError();
   IntegralLevelBuffer[index] = PID.GetIntegralLevel();
   ColorBuffer[index] = GetColorIndex();
}


//+------------------------------------------------------------------+
//| Display PID status                                               |
//+------------------------------------------------------------------+
void UpdateStatus()
{
   Comment(
      "PID MOVING AVERAGE (M1)\n",
      "==============================\n",
      "P : ", CurrentP,
      "  (", DoubleToString(CurrentP * 0.001, 3), ")\n",
      "I : ", CurrentI,
      "  (", DoubleToString(CurrentI * 0.0001, 5), ")\n",
      "D : ", CurrentD,
      "  (", DoubleToString(CurrentD * 0.1, 3), ")\n",
      "M : ", DoubleToString(CurrentMaxIntegral, 0),
      "  (", DoubleToString(CurrentMaxIntegral * 10.0, 1), ")\n",
      "\n",
      PID.GetStatus(),
      "\n\n",
      "------------------------------\n",
      "P / N+P : Change Proportional\n",
      "I / N+I : Change Integral\n",
      "D / N+D : Change Derivative\n",
      "M / N+M : Change Max Integral\n",
      "Hold N to decrease"
   );
}


//+------------------------------------------------------------------+
//| Initialization                                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   if(_Period != PERIOD_M1)
   {
      Print("PID Moving Average requires M1 timeframe.");
      return INIT_FAILED;
   }

   //--- Bind buffers
   SetIndexBuffer(0, PIDBuffer, INDICATOR_DATA);
   SetIndexBuffer(1, ColorBuffer, INDICATOR_COLOR_INDEX);
   SetIndexBuffer(2, CurrentErrorBuffer, INDICATOR_DATA);
   SetIndexBuffer(3, IntegralLevelBuffer, INDICATOR_DATA);

   ArraySetAsSeries(PIDBuffer, true);
   ArraySetAsSeries(ColorBuffer, true);
   ArraySetAsSeries(CurrentErrorBuffer, true);
   ArraySetAsSeries(IntegralLevelBuffer, true);

   //--- Hidden buffers
   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   PlotIndexSetInteger(0, PLOT_COLOR_INDEXES, 3);

   PlotIndexSetInteger(1, PLOT_DRAW_TYPE, DRAW_NONE);
   PlotIndexSetInteger(2, PLOT_DRAW_TYPE, DRAW_NONE);

   //--- Initialize runtime parameters
   CurrentP = (int)MathMax(0, InpP);
   CurrentI = (int)MathMax(0, InpI);
   CurrentD = (int)MathMax(0, InpD);

   CurrentMaxIntegral = MathMax(0.0, InpMaxIntegral);

   //--- Initialize PID
   PID.Configure(
      CurrentP * 0.001,
      CurrentI * 0.0001,
      CurrentD * 0.1,
      CurrentMaxIntegral * 10.0
   );

   IndicatorSetString(
      INDICATOR_SHORTNAME,
      "PID Moving Average (M1)"
   );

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
      case 'P':
         CurrentP = (int)MathMax(0, CurrentP + change);
         break;

      case 'I':
         CurrentI = (int)MathMax(0, CurrentI + change);
         break;

      case 'D':
         CurrentD = (int)MathMax(0, CurrentD + change);
         break;

      case 'M':
         CurrentMaxIntegral = MathMax(
            0.0,
            CurrentMaxIntegral + change
         );
         break;

      default:
         changed = false;
         break;
   }

   if(changed)
      UpdatePID();
}


//+------------------------------------------------------------------+
//| Deinitialization                                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   Comment("");
}


//+------------------------------------------------------------------+
//| Calculation                                                      |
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
   ArraySetAsSeries(open, true);
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low, true);
   ArraySetAsSeries(close, true);

   //===============================================================
   // Initial calculation / history reload
   //===============================================================
   if(prev_calculated == 0 || LastProcessedTime == 0)
   {
      PID.Reset();

      for(int i = rates_total - 1; i >= 1; i--)
      {
         PIDBuffer[i] = PID.Calculate(
            open[i],
            high[i],
            low[i],
            close[i]
         );

         StorePIDState(i);
      }

      LastProcessedTime = time[1];

      PIDBuffer[0] = PID.GetValue();
      StorePIDState(0);

      UpdateStatus();

      return rates_total;
   }

   //===============================================================
   // Find last processed candle
   //===============================================================
   int last_shift = iBarShift(
      _Symbol,
      PERIOD_M1,
      LastProcessedTime,
      true
   );

   //===============================================================
   // History changed / previous candle unavailable
   //===============================================================
   if(last_shift < 0)
   {
      PID.Reset();

      for(int i = rates_total - 1; i >= 1; i--)
      {
         PIDBuffer[i] = PID.Calculate(
            open[i],
            high[i],
            low[i],
            close[i]
         );

         StorePIDState(i);
      }

      LastProcessedTime = time[1];
   }

   //===============================================================
   // Process newly closed candles
   //===============================================================
   else if(last_shift >= 2)
   {
      for(int i = last_shift - 1; i >= 1; i--)
      {
         PIDBuffer[i] = PID.Calculate(
            open[i],
            high[i],
            low[i],
            close[i]
         );

         StorePIDState(i);
      }

      LastProcessedTime = time[1];
   }

   //===============================================================
   // Hold output during current candle
   //===============================================================
   PIDBuffer[0] = PID.GetValue();
   StorePIDState(0);

   UpdateStatus();

   return rates_total;
}

/*
Reading buffers from an EA:

CopyBuffer(handle, 0, 0, count, ma);            // PID MA
CopyBuffer(handle, 1, 0, count, colors);        // Color index
CopyBuffer(handle, 2, 0, count, errors);        // Current error
CopyBuffer(handle, 3, 0, count, integralLevel); // Integral level (%)
*/