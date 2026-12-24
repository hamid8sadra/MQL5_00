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
#property indicator_buffers 3
#property indicator_plots   3
//--- plot m
#property indicator_label1  "middle"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrBlue
#property indicator_style1  STYLE_DASHDOT
#property indicator_width1  3

//--- plot u
#property indicator_label2  "upper"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrBlue
#property indicator_style2  STYLE_DASHDOT
#property indicator_width2  3

//--- plot l
#property indicator_label3  "lower"
#property indicator_type3   DRAW_LINE
#property indicator_color3  clrBlue
#property indicator_style3  STYLE_DASHDOT
#property indicator_width3  3

double         mBuffer[];
double         uBuffer[];
double         lBuffer[];
input int INP_Period = 60;
input int INP_Flexibility = 2;
input double INP_STD = 1.65;
//---
int sWindow = 0;
int sTopK = 0;
int bars = 0;
double STD =0;
//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
  {
//--- indicator buffers mapping
   SetIndexBuffer(0,mBuffer,INDICATOR_DATA);
   SetIndexBuffer(1,uBuffer,INDICATOR_DATA);
   SetIndexBuffer(2,lBuffer,INDICATOR_DATA);
   PlotIndexSetInteger(0,PLOT_SHIFT,0);
   PlotIndexSetInteger(1,PLOT_SHIFT,0);
   PlotIndexSetInteger(2,PLOT_SHIFT,0);
   //---
   sWindow = INP_Period;
   if(sWindow<3) sWindow=3;
   
   sTopK = INP_Flexibility;
   if(sTopK<1) {sTopK=1;}
   if(sTopK>sWindow) {sTopK=sWindow;}
   
   STD = INP_STD;
   if(STD<0.1){STD=0.1;}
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

   //---
      double tPrice[];
      bars=1+sTopK+5*sWindow;
      //bars = MathMax(bars,(int)ChartGetInteger(0, CHART_VISIBLE_BARS));
      if(rates_total<bars){return(rates_total);}
      ArrayCopy(tPrice,price,0,rates_total-bars,bars);
      xRow = CRowDouble(tPrice);
      ssa.SSAClearData(sModel);
      ssa.SSAAddSequence(sModel, xRow, bars);
      ssa.SSAAnalyzeSequence(sModel, xRow, bars,trendRow, noiseRow);
      double tMBuffer[];
      trendRow.ToArray(tMBuffer);
      ArrayCopy(mBuffer,tMBuffer,rates_total-bars,0,bars);
      ArrayCopy(uBuffer,tMBuffer,rates_total-bars,0,bars);
      ArrayCopy(lBuffer,tMBuffer,rates_total-bars,0,bars);
      noiseRow.ToArray(tMBuffer);
      vector vBuffer;
      vBuffer.Assign(tMBuffer);
      double std = vBuffer.Std()*STD;
      for(int i=rates_total-bars; i<rates_total; i++){
         uBuffer[i] += std;
         lBuffer[i] -= std;
      }
      PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,rates_total-bars);
      PlotIndexSetInteger(1,PLOT_DRAW_BEGIN,rates_total-bars);
      PlotIndexSetInteger(2,PLOT_DRAW_BEGIN,rates_total-bars);

   //---
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
