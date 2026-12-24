//+------------------------------------------------------------------+
//|                                                    SSA-v1.00.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
/*
 get price[]
 make trend[] >> buffer
 
*/
#include <Math/Alglib/dataanalysis.mqh>
CSSA ssa;
CSSAModel sModel;
CRowDouble xRow;
CRowDouble trendRow;
CRowDouble noiseRow;

#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#property indicator_chart_window
#property indicator_buffers 1
#property indicator_plots   1
//--- plot m
#property indicator_label1  "middle"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrBlue
#property indicator_style1  STYLE_SOLID
#property indicator_width1  3
double         tBuffer[];
input int INP_Window = 3;
input int INP_TopK = 2;
input int INP_PastBars = 14;
//---
int sWindow = INP_Window;
int sTopK = INP_TopK;
int pastBars = INP_PastBars;
//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
  {
//--- indicator buffers mapping
   SetIndexBuffer(0,tBuffer,INDICATOR_DATA);
   PlotIndexSetInteger(0,PLOT_SHIFT,0);
   PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,0);
   //---
   ssa.SSACreate(sModel);
   ssa.SSASetWindow(sModel, sWindow);
   ssa.SSASetAlgoTopKDirect(sModel, sTopK);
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
   if(rates_total <= pastBars + sWindow) return(rates_total);

//---
   
   xRow = CRowDouble(price);
   ssa.SSAAddSequence(sModel, xRow, rates_total);
   ssa.SSAAnalyzeSequence(sModel, xRow, pastBars,trendRow, noiseRow);
   static double tempTrend[];
   trendRow.ToArray(tempTrend);
   ArrayCopy(tBuffer,tempTrend,rates_total-pastBars,0,pastBars);
   printf("");
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
