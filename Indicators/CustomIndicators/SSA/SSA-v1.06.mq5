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

double         mBuffer[];
input int INP_Window = 60;
input int INP_TopK = 1;
enum eAnalyze{All,Recent};
input eAnalyze AnalyzeBars = Recent;
//---
int sWindow = 0;
int sTopK = 0;
int pastBars = 0;
int startDraw = 0;
//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
  {
//--- indicator buffers mapping
   SetIndexBuffer(0,mBuffer,INDICATOR_DATA);
   PlotIndexSetInteger(0,PLOT_SHIFT,0);
   //---
   sWindow = INP_Window;
   if(sWindow<3) sWindow=3;
   
   sTopK = INP_TopK;
   if(sTopK<1) {sTopK=1;}
   if(sTopK>sWindow) {sTopK=sWindow;}
   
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
   if(prev_calculated == rates_total) return(rates_total);
   static int size=0, start=0, draw=0;
   static double temp_price[];
   static double temp_mBuffer[];
  //---
  if(AnalyzeBars == All){
      size = rates_total; 
      start = 0;
      draw = 0;
      //---
      ArrayCopy(temp_price,price,0,start,size);
      xRow = CRowDouble(temp_price);
      //---
      ssa.SSAAddSequence(sModel, xRow, size);
      ssa.SSAAnalyzeSequence(sModel, xRow, size,trendRow, noiseRow);
      //---
      trendRow.ToArray(temp_mBuffer);
      ArrayCopy(mBuffer,temp_mBuffer,start,0,size);
      //---
      PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,draw);
      return(rates_total);
  }
  //---
  if(AnalyzeBars == Recent){
      size = sWindow +1; 
      start = rates_total-size;
      draw = rates_total - sWindow;
      if(rates_total<=size) {return(rates_total);}
      //---
      ArrayCopy(temp_price,price,0,start,size);
      xRow = CRowDouble(temp_price);
      static bool firstRow= true;
      if(firstRow){ssa.SSAAddSequence(sModel, xRow, size); firstRow= false;}
      //---
      ssa.SSAAppendPointAndUpdate(sModel, price[rates_total-1], 1);
      ssa.SSAAnalyzeSequence(sModel, xRow, size,trendRow, noiseRow);
      //---
      trendRow.ToArray(temp_mBuffer);
      ArrayCopy(mBuffer,temp_mBuffer,start,0,size);
      //---
      PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,start);
      return(rates_total);
  
  }
      
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
