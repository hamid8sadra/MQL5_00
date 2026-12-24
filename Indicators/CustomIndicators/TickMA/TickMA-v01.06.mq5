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
#property indicator_label1  "trend"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrMagenta
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2

#property indicator_label2  "tp"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrDodgerBlue
#property indicator_style2  STYLE_SOLID
#property indicator_width2  2

#property indicator_label3  "sl"
#property indicator_type3   DRAW_LINE
#property indicator_color3  clrDodgerBlue
#property indicator_style3  STYLE_SOLID
#property indicator_width3  2

//--- input parameters
enum trendModEnum {quaintileTrend,meanTrend};
enum sltpModEnum  {quaintileSLTP,stdSLTP};

input trendModEnum  trendMod = meanTrend;
input sltpModEnum  sltpMod = quaintileSLTP;

input int   inp_TrendTune=12;
input int   inp_SlTpTune=7;

input double   inp_QLevel = 0.9;
input double   inp_SLevel = 1.5;

double step = MathPow(M_E,0.5);
int tickTrendPeriod = (int)MathPow(step,inp_TrendTune);
int tickSlTpPeriod = (int)MathPow(step,inp_SlTpTune);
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
   SetIndexBuffer(1,tpBuffer,INDICATOR_DATA);
   SetIndexBuffer(2,slBuffer,INDICATOR_DATA);
   
   
   PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,0);
   PlotIndexSetInteger(1,PLOT_DRAW_BEGIN,0);
   PlotIndexSetInteger(2,PLOT_DRAW_BEGIN,0);
   
//---
   vTrend.Resize(tickTrendPeriod,0);
   vTrend.Fill(0);
   ArrayResize(dTrend,tickTrendPeriod,0);
   ArrayFill(dTrend,0,tickTrendPeriod,0);
   
   vSlTp.Resize(tickSlTpPeriod,0);
   vSlTp.Fill(0);
   ArrayResize(dSlTp,tickSlTpPeriod,0);
   ArrayFill(dSlTp,0,tickSlTpPeriod,0);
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
   
   ArraySetAsSeries(dSlTp,true);
   ArrayResize(dSlTp,tickSlTpPeriod-1,0);
   ArraySetAsSeries(dSlTp,false);
   ArrayResize(dSlTp,tickSlTpPeriod,0);
   dSlTp[tickSlTpPeriod-1]=tick.bid;
   vSlTp.Assign(dSlTp);
   
   //---
   if(trendMod==meanTrend)
      trendBuffer[rates_total-1]=vTrend.Mean();
   
   if(trendMod==quaintileTrend)
      trendBuffer[rates_total-1]=vTrend.Quantile(0.5);
   
   if(sltpMod==quaintileSLTP){
      double mid = vSlTp.Quantile(0.5);
      double uper = vSlTp.Quantile(inp_QLevel) - mid;
      double lwer = vSlTp.Quantile(1-inp_QLevel) - mid;
      tpBuffer[rates_total-1]= trendBuffer[rates_total-1] + uper;
      slBuffer[rates_total-1]= trendBuffer[rates_total-1] + lwer;
   }
   
   if(sltpMod==stdSLTP){
      double stdValue = vSlTp.Std();
      tpBuffer[rates_total-1]= trendBuffer[rates_total-1] + stdValue*inp_SLevel;
      slBuffer[rates_total-1]= trendBuffer[rates_total-1] - stdValue*inp_SLevel;
   }
   
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
