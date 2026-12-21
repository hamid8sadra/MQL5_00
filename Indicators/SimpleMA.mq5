//+------------------------------------------------------------------+
//|                                                     SimpleMA.mq5 |
//|                          Simple Moving Average (chart indicator) |
//+------------------------------------------------------------------+
#property copyright   ""
#property version     "1.00"
#property description "Simple Moving Average (SMA) drawn in the main chart window."

#property indicator_chart_window
#property indicator_buffers 1
#property indicator_plots   1

//--- plot SMA
#property indicator_label1  "SMA"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrDodgerBlue
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2

//--- inputs
input int                InpPeriod       = 14;           // Averaging period
input ENUM_APPLIED_PRICE InpAppliedPrice = PRICE_CLOSE;  // Applied price
input int                InpShift        = 0;            // Horizontal shift (bars)

//--- indicator buffer
double  MaBuffer[];

//--- short name shown in the Data Window / chart legend
string  g_short_name;

//+------------------------------------------------------------------+
//| Returns the selected price of a bar (index in non-series order).  |
//+------------------------------------------------------------------+
double GetAppliedPrice(const double &open[], const double &high[],
                       const double &low[],  const double &close[],
                       const int    index,
                       const ENUM_APPLIED_PRICE price_type)
  {
   switch(price_type)
     {
      case PRICE_OPEN:     return(open[index]);
      case PRICE_HIGH:     return(high[index]);
      case PRICE_LOW:      return(low[index]);
      case PRICE_CLOSE:    return(close[index]);
      case PRICE_MEDIAN:   return((high[index] + low[index]) * 0.5);
      case PRICE_TYPICAL:  return((high[index] + low[index] + close[index]) / 3.0);
      case PRICE_WEIGHTED: return((high[index] + low[index] + close[index] * 2.0) * 0.25);
      default:             return(close[index]);
     }
  }

//+------------------------------------------------------------------+
//| Custom indicator initialization function                          |
//+------------------------------------------------------------------+
int OnInit()
  {
   //--- validate inputs
   if(InpPeriod < 1)
     {
      PrintFormat("%s: invalid period %d, must be >= 1", __FUNCTION__, InpPeriod);
      return(INIT_PARAMETERS_INCORRECT);
     }

   //--- bind the buffer (ascending, non-series order as provided by OnCalculate)
   SetIndexBuffer(0, MaBuffer, INDICATOR_DATA);
   ArraySetAsSeries(MaBuffer, false);

   //--- bars that cannot produce a value
   PlotIndexSetInteger(0, PLOT_DRAW_BEGIN, InpPeriod - 1);
   PlotIndexSetInteger(0, PLOT_SHIFT, InpShift);

   //--- descriptive name
   g_short_name = StringFormat("SimpleMA(%d)", InpPeriod);
   IndicatorSetString(INDICATOR_SHORTNAME, g_short_name);
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);

   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Custom indicator iteration function                               |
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
   //--- not enough history yet
   if(rates_total < InpPeriod)
      return(0);

   //--- first pass: mark bars without a full window as empty
   if(prev_calculated == 0)
     {
      for(int i = 0; i < InpPeriod - 1 && i < rates_total; i++)
         MaBuffer[i] = EMPTY_VALUE;
     }

   //--- recompute from the last calculated bar to keep the current bar fresh
   int start = (prev_calculated > 1) ? prev_calculated - 1 : InpPeriod - 1;
   if(start < InpPeriod - 1)
      start = InpPeriod - 1;

   for(int i = start; i < rates_total && !IsStopped(); i++)
     {
      double sum = 0.0;
      for(int j = i - InpPeriod + 1; j <= i; j++)
         sum += GetAppliedPrice(open, high, low, close, j, InpAppliedPrice);

      MaBuffer[i] = sum / InpPeriod;
     }

   return(rates_total);
  }
//+------------------------------------------------------------------+
