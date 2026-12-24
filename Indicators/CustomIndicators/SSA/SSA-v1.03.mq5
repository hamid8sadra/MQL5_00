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
double         mBuffer[];
double         pBuffer[];
input int INP_Window = 60;
input int INP_TopK = 1;
input int INP_PastBars = 120;
int INP_StartDraw = 1000; //  0 for draw bar 0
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
   SetIndexBuffer(1,pBuffer,INDICATOR_DATA);
   PlotIndexSetInteger(0,PLOT_SHIFT,0);
   PlotIndexSetInteger(1,PLOT_SHIFT,0);
   //---
//int sWindow = INP_Window;
//int sTopK = INP_TopK;
//int pastBars = INP_PastBars;
//int startDraw = INP_StartDraw;
   sWindow = INP_Window;
   if(sWindow<3) sWindow=3;
   sTopK = INP_TopK;
   if(sTopK<1) {sTopK=1;}
   if(sTopK>sWindow) {sTopK=sWindow;}
   pastBars = INP_PastBars;
   if(pastBars<sWindow+1){pastBars=sWindow+1;}
   startDraw = INP_StartDraw;
   if(startDraw<pastBars+1){startDraw=pastBars+1;}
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
      int size=0;
      int start=0;
      if(startDraw==0){start=0; size=rates_total;}
      else{size= MathMin(rates_total,startDraw); start = rates_total-size;}
      double temp_price[];
      ArrayCopy(temp_price,price,0,start,size);
      xRow = CRowDouble(temp_price);
      ssa.SSAAddSequence(sModel, xRow, size);
      ssa.SSAAnalyzeSequence(sModel, xRow, size,trendRow, noiseRow);
      double temp_mBuffer[];
      trendRow.ToArray(temp_mBuffer);
      ArrayCopy(mBuffer,temp_mBuffer,start,0,size);
      ArrayCopy(pBuffer,price);
      PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,start);
      PlotIndexSetInteger(1,PLOT_DRAW_BEGIN,start);
      
      return(rates_total);
   }
   if(prev_calculated == rates_total) return(rates_total);
   
   ssa.SSAAppendPointAndUpdate(sModel, price[rates_total-1], 1);
   ssa.SSAAnalyzeLast(sModel,1,trendRow,noiseRow); // (CSSAModel &s,int nticks,CRowDouble &trend,CRowDouble &noise)
   double mLast[];
   trendRow.ToArray(mLast);
   mBuffer[rates_total-1] = mLast[0];
   pBuffer[rates_total-1] = price[rates_total-1];
   //s.m_NBasis>0 s.m_WindowWidth>0 
//---
   //printf("");
   
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
