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
#property indicator_buffers 2
#property indicator_plots   2
//--- plot m
#property indicator_label1  "middle"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrBlue
#property indicator_style1  STYLE_DASHDOT
#property indicator_width1  3

#property indicator_label2  "price"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrRed
#property indicator_style2  STYLE_DASH
#property indicator_width2  3
double         tBuffer[];
input int INP_Window = 3;
 int INP_TopK = 2;
input int INP_PastBars = 14;
//---
int sWindow = INP_Window;
int sTopK = INP_Window;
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
   ssa.SSASetAlgoTopKRealtime(sModel, sTopK);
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
   if(prev_calculated==0){
   xRow = CRowDouble(price);
   ssa.SSAAddSequence(sModel, xRow, rates_total);
   ssa.SSAAnalyzeSequence(sModel, xRow, rates_total,trendRow, noiseRow);
   trendRow.ToArray(tBuffer);
   return(rates_total);
   }
   if(prev_calculated == rates_total) return(rates_total);
   
   ssa.SSAAppendPointAndUpdate(sModel, price[rates_total-1], 1);
   ssa.SSAAnalyzeLast(sModel,1,trendRow,noiseRow); // (CSSAModel &s,int nticks,CRowDouble &trend,CRowDouble &noise)
   double tLast[];
   trendRow.ToArray(tLast);
   tBuffer[rates_total-1] = tLast[0];
   //s.m_NBasis>0 s.m_WindowWidth>0 
//---
   
   printf("");
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
