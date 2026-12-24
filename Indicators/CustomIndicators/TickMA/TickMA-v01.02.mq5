//+------------------------------------------------------------------+
//|                                                TickMA-v01.00.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#property description "Tick Moving Average"

#property indicator_chart_window
#property indicator_buffers 3
#property indicator_plots   3
//--- plot close
#property indicator_label1  "close"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrDodgerBlue
#property indicator_style1  STYLE_SOLID
#property indicator_width1  3

//--- plot high
#property indicator_label2  "high"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrRed
#property indicator_style2  STYLE_SOLID
#property indicator_width2  3

//--- plot low
#property indicator_label3  "low"
#property indicator_type3   DRAW_LINE
#property indicator_color3  clrGreen
#property indicator_style3  STYLE_SOLID
#property indicator_width3  3

//--- input parameters
input int   inp_PeriodTune=5;
int periodTune ;
input int   inp_Shift=0;
int shift;
double step = M_E;
int tickPeriod;
//--- indicator buffers
double         closeBuffer[];
double         highBuffer[];
double         lowBuffer[];

//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
  {
   periodTune = inp_PeriodTune;
   if(periodTune<0) {periodTune=0;}
   tickPeriod = (int)MathPow(step,periodTune);
   shift = inp_Shift;
//--- indicator buffers mapping
   SetIndexBuffer(0,closeBuffer,INDICATOR_DATA);
   SetIndexBuffer(1,highBuffer,INDICATOR_DATA);
   SetIndexBuffer(2,lowBuffer,INDICATOR_DATA);
   
   PlotIndexSetInteger(0,PLOT_SHIFT,shift);
   PlotIndexSetInteger(1,PLOT_SHIFT,shift);
   PlotIndexSetInteger(2,PLOT_SHIFT,shift);
   
   PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,0);
   PlotIndexSetInteger(1,PLOT_DRAW_BEGIN,0);
   PlotIndexSetInteger(2,PLOT_DRAW_BEGIN,0);
//---

//---
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Custom indicator iteration function                              |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const int begin,
                const double &price[])
  {
//--- first load
//--- runtime
   MqlTick ticks[];
   int copied = CopyTicks(Symbol(), ticks, COPY_TICKS_ALL, 0, tickPeriod);
   if(copied<(int)(tickPeriod)) {return(prev_calculated);}
   //if(copied<=0) {return(prev_calculated);}
   double p[];
   ArrayResize(p,copied);
   for(int i=0; i<copied; i++)
      p[i] = ticks[i].bid;
   //ArraySetAsSeries(p,true);
   vector v;
   v.Assign(p);
   closeBuffer[rates_total-1] = v.Mean();
   //highBuffer[rates_total-1] = v.Quantile(0.90);
   //lowBuffer[rates_total-1] = v.Quantile(0.10);
   highBuffer[rates_total-1] = v.Percentile(90);
   lowBuffer[rates_total-1] = v.Percentile(10);
   //---
   int candles =(int)((ticks[copied-1].time - ticks[0].time )/60);
   static int min = tickPeriod;
   static int max = 0;
   min = MathMin(min,candles);
   max = MathMax(max, candles);
   Comment(tickPeriod,"\nperiod ",candles,"\nmin ",min,"\nmax ",max);
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
