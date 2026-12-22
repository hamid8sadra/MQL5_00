//+------------------------------------------------------------------+
//|                                                TickMA-v01.00.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#property description "Tick Moving Average"

#property indicator_separate_window
#property indicator_buffers 1
#property indicator_plots   1
//--- plot close
#property indicator_label1  "trend"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrMagenta
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2

//--- input parameters
enum trendModEnum {quaintile,Percentile};

input trendModEnum  trendMod = quaintile;

input int   inp_TrendTune=12;

input double   inp_QLevel = 0.9;

double step = MathPow(M_E,0.5);
int tickTrendPeriod = (int)MathPow(step,inp_TrendTune);
//--- indicator buffers
double         trendBuffer[],tpBuffer[],slBuffer[];
vector vTrend,vSlTp;
double dTrend[],dSlTp[];
//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
  {
//--- indicator buffers mapping
   SetIndexBuffer(0,trendBuffer,INDICATOR_DATA);
//---
   vTrend.Resize(tickTrendPeriod,0);
   vTrend.Fill(0);
   ArrayResize(dTrend,tickTrendPeriod,0);
   ArrayFill(dTrend,0,tickTrendPeriod,0);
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
   
   ArraySetAsSeries(dTrend,true);
   ArrayResize(dTrend,tickTrendPeriod-1,0);
   ArraySetAsSeries(dTrend,false);
   ArrayResize(dTrend,tickTrendPeriod,0);
   dTrend[tickTrendPeriod-1]=tick.bid;
   vTrend.Assign(dTrend);
   //---
   static bool show = false;
   if(!show){
      show = true;
      for(int i=0; i<tickTrendPeriod; i++)
         if(vTrend[i]==0)
            show=false;
            return(0);
   }
   static bool set = false;
   if(show && !set){
      PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,rates_total-1);
      set=true;
   }
//---
   
   if(trendMod==quaintile){
      double mid = vTrend.Quantile(0.5);
      double up = vTrend.Quantile(inp_QLevel) - mid;
      double dn = mid - vTrend.Quantile(1-inp_QLevel);
      if(up==0 || dn==0){return(0);}
      trendBuffer[rates_total-1]= MathLog(up/dn);
   }
   
   if(trendMod==Percentile){
      double mid = vTrend.Percentile(50);
      double up = vTrend.Percentile((int)(100*inp_QLevel)) - mid;
      double dn = mid - vTrend.Percentile(100-(int)(100*inp_QLevel));
      if(up==0 || dn==0){return(0);}
      trendBuffer[rates_total-1]= MathLog(up/dn);
   }
   
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
