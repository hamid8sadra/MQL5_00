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
#property indicator_buffers 1
#property indicator_plots   1
//--- plot h
#property indicator_label1  "tma"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrDodgerBlue
#property indicator_style1  STYLE_SOLID
#property indicator_width1  3

//--- input parameters
input int   inp_PeriodTune=5;
int periodTune ;
input int   inp_Shift=0;
int shift;
double step = M_E;
int tickPeriod;
//--- indicator buffers
double         tmaBuffer[];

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
   SetIndexBuffer(0,tmaBuffer,INDICATOR_DATA);
   PlotIndexSetInteger(0,PLOT_SHIFT,shift);
   PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,0);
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
   if(copied<tickPeriod) {return(prev_calculated);}
   double p[];
   ArrayResize(p,tickPeriod);
   for(int i=0; i<tickPeriod; i++)
      p[i] = ticks[i].bid;
   //ArraySetAsSeries(p,true);
   vector v;
   v.Assign(p);
   tmaBuffer[rates_total-1] = v.Mean();
   //---
   int candles =(int)((ticks[tickPeriod-1].time - ticks[0].time )/60);
   static int min = tickPeriod;
   static int max = 0;
   min = MathMin(min,candles);
   max = MathMax(max, candles);
   Comment(tickPeriod,"\nperiod ",candles,"\nmin ",min,"\nmax ",max);
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
