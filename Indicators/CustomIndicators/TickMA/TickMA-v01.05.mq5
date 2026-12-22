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
#property indicator_buffers 2
#property indicator_plots   2
//--- plot close
#property indicator_label1  "high"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrDodgerBlue
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2

#property indicator_label2  "low"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrDodgerBlue
#property indicator_style2  STYLE_SOLID
#property indicator_width2  2

//--- input parameters
enum mode {quaintile=0,percentile=1,mean=2,median=3};

input mode  Mod = quaintile;
input int   inp_level = 50;
input int   inp_PeriodTune=2;
input int   inp_Shift=0;
input color inp_color = NULL;

int level = inp_level;
int periodTune ;
int shift;
double step = MathPow(M_E,0.5);
int tickPeriod;
//--- indicator buffers
double         highBuffer[];
double         lowBuffer[];
vector v;
double d[];
//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
  {
   periodTune = inp_PeriodTune;
   if(periodTune<0) {periodTune=0;}
   tickPeriod = (int)MathPow(step,periodTune);
   shift = inp_Shift;
   if(level>100){level=100;}
   if(level<0){level=0;}
//--- indicator buffers mapping
   SetIndexBuffer(0,highBuffer,INDICATOR_DATA);
   SetIndexBuffer(1,lowBuffer,INDICATOR_DATA);
   
   PlotIndexSetInteger(0,PLOT_SHIFT,shift);
   PlotIndexSetInteger(1,PLOT_SHIFT,shift);
   
   PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,0);
   PlotIndexSetInteger(1,PLOT_DRAW_BEGIN,0);
   
   if(inp_color!=NULL){
      PlotIndexSetInteger(0,PLOT_LINE_COLOR,inp_color);
      PlotIndexSetInteger(1,PLOT_LINE_COLOR,inp_color);
   }
//---
   v.Resize(tickPeriod,0);
   v.Fill(0);
   ArrayResize(d,tickPeriod,0);
   ArrayFill(d,0,tickPeriod,0);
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
//--- runtime
   MqlTick tick;
   SymbolInfoTick(_Symbol,tick);
   ArraySetAsSeries(d,true);
   ArrayResize(d,tickPeriod-1,0);
   ArraySetAsSeries(d,false);
   ArrayResize(d,tickPeriod,0);
   d[tickPeriod-1]=tick.bid;
   v.Assign(d);
   //---
   if(Mod==mean)
      highBuffer[rates_total-1]=v.Mean();
   
   if(Mod==median)
      highBuffer[rates_total-1]=v.Median();
   
   if(Mod==quaintile){
      highBuffer[rates_total-1]=v.Quantile((double)level/100);
      lowBuffer[rates_total-1]=v.Quantile((double)(100-level)/100);
   }
   
   if(Mod==percentile){
      highBuffer[rates_total-1]=v.Percentile(level);
      lowBuffer[rates_total-1]=v.Percentile(100-level);
   }
   
   //---
   static bool draw=false;
   if(!draw)
      if(v[0] !=0){
         PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,rates_total);
         PlotIndexSetInteger(1,PLOT_DRAW_BEGIN,rates_total);
         draw=true;
      }
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
