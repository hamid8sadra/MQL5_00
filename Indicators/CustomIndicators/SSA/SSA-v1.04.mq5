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
CRowDouble xRow;

CSSAModel sModel1;
CRowDouble trendRow1;
CRowDouble noiseRow1;

CSSAModel sModel2;
CRowDouble trendRow2;
CRowDouble noiseRow2;

#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#property indicator_chart_window
#property indicator_buffers 2
#property indicator_plots   2
//--- plot m
#property indicator_label1  "slow"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrBlue
#property indicator_style1  STYLE_DASHDOT
#property indicator_width1  3

#property indicator_label2  "fast"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrRed
#property indicator_style2  STYLE_DASH
#property indicator_width2  3
double         k1Buffer[];
double         k2Buffer[];
input int INP_Window = 60;
//input int INP_TopK = 1;
//input int INP_PastBars = 120;
input int INP_StartDraw = 1000; //  0 for draw bar 0
//---
int sWindow = 0;
int pastBars = 0;
int startDraw = 0;
//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
  {
//--- indicator buffers mapping
   SetIndexBuffer(0,k1Buffer,INDICATOR_DATA);
   SetIndexBuffer(1,k2Buffer,INDICATOR_DATA);
   PlotIndexSetInteger(0,PLOT_SHIFT,0);
   PlotIndexSetInteger(1,PLOT_SHIFT,0);
   //---
   sWindow = INP_Window;
   if(sWindow<3) sWindow=3;
   pastBars = sWindow+1;
   startDraw = INP_StartDraw;
   if(startDraw<pastBars+1){startDraw=pastBars+1;}
   //---
   ssa.SSACreate(sModel1);
   ssa.SSASetWindow(sModel1, sWindow);
   ssa.SSASetAlgoTopKRealtime(sModel1, 1);
   
   ssa.SSACreate(sModel2);
   ssa.SSASetWindow(sModel2, sWindow);
   ssa.SSASetAlgoTopKRealtime(sModel2, 2);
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
      int size=0;
      int start=0;
      if(startDraw==0){start=0; size=rates_total;}
      else{size= MathMin(rates_total,startDraw); start = rates_total-size;}
      //---
      double temp_price[];
      ArrayCopy(temp_price,price,0,start,size);
      xRow = CRowDouble(temp_price);
      //---sModel1
      ssa.SSAAddSequence(sModel1, xRow, size);
      ssa.SSAAnalyzeSequence(sModel1, xRow, size,trendRow1, noiseRow1);
      double temp_k1Buffer[];
      trendRow1.ToArray(temp_k1Buffer);
      ArrayCopy(k1Buffer,temp_k1Buffer,start,0,size);
      ArrayFree(temp_k1Buffer);
      //---sModel2
      ssa.SSAAddSequence(sModel2, xRow, size);
      ssa.SSAAnalyzeSequence(sModel2, xRow, size,trendRow2, noiseRow2);
      double temp_k2Buffer[];
      trendRow2.ToArray(temp_k2Buffer);
      ArrayCopy(k2Buffer,temp_k2Buffer,start,0,size);
      ArrayFree(temp_k2Buffer);
      //---
      PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,start);
      PlotIndexSetInteger(1,PLOT_DRAW_BEGIN,start);
      
      return(rates_total);
   }
   if(prev_calculated == rates_total) return(rates_total);
   static double Last[];
   //---
   ssa.SSAAppendPointAndUpdate(sModel1, price[rates_total-1], 1);
   ssa.SSAAnalyzeLast(sModel1,1,trendRow1,noiseRow1);
   trendRow1.ToArray(Last);
   k1Buffer[rates_total-1] = Last[0];
   //---
   ssa.SSAAppendPointAndUpdate(sModel2, price[rates_total-1], 1);
   ssa.SSAAnalyzeLast(sModel2,1,trendRow2,noiseRow2);
   trendRow2.ToArray(Last);
   k2Buffer[rates_total-1] = Last[0];
   
//---
   //printf("");
   
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
