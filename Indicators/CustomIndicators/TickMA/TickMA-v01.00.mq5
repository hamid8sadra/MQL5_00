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
input int   inp_Shift=0;
int shift;
int periodTune ;
double step = M_E;
int period;
vector ticPrice;
MqlTick ticks[],tick;
//--- indicator buffers
double         tmaBuffer[];

//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
  {
   periodTune = inp_PeriodTune;
   if(periodTune<0) {periodTune=0;}
   period = (int)MathPow(step,periodTune);
   shift = inp_Shift;
//--- indicator buffers mapping
   SetIndexBuffer(0,tmaBuffer,INDICATOR_DATA);
   PlotIndexSetInteger(0,PLOT_SHIFT,shift);
   PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,0);
//---
/*
   datetime StartDate = iTime(_Symbol,PERIOD_CURRENT,bars);
   datetime EndDate = TimeCurrent();
   int size = CopyTicksRange(Symbol(), ticks, COPY_TICKS_ALL, StartDate * 1000, EndDate * 1000);

      datetime startTime = iTime(_Symbol,PERIOD_CURRENT,rates_total-1);
      datetime startTime = iTime(_Symbol,PERIOD_CURRENT,bars);
      datetime endTime = TimeCurrent();
      int size = CopyTicksRange(Symbol(), ticks, COPY_TICKS_ALL, startTime * 1000, endTime * 1000);
      printf((string)size+" ticks copied --------------");
      //---
      int index[];
      int lastTick=0;
      ArrayResize(index,size,0);
      
      for(int i=0; i<rates_total; i++){
         for(int j=lastTick; j<size; j++){
            datetime candleTime = iTime(_Symbol,PERIOD_CURRENT,rates_total-i);
            datetime tickTime = ticks[j].time;
            if(tickTime<=candleTime){index[i] = j;}
            else{lastTick = j; break;}
         }
      }

*/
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
  {   return(rates_total);

//--- first load
   if(prev_calculated==0){
      int visibleBars = (int)ChartGetInteger(0,CHART_VISIBLE_BARS,0);
      for(int i=rates_total-1; i>rates_total-visibleBars; i--){
         datetime candleTime = iTime(_Symbol,PERIOD_CURRENT,rates_total-i);
         MqlTick tempTiks[];
         int size = 0;
         while(size<=0){
            size = CopyTicks(Symbol(), tempTiks, COPY_TICKS_ALL, candleTime * 1000,(uint) period);
         }
         double sum=0;
         for(int j=0; j<size; j++)
            sum += tempTiks[j].bid;
         tmaBuffer[i] = sum / (double)size;
      }

      printf("");
   }
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
