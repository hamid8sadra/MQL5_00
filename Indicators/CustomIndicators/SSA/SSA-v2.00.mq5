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
CRowDouble predictRow;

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
#property indicator_style1  STYLE_DASHDOT
#property indicator_width1  3

double         mBuffer[];
input int INP_Period = 30;
input int INP_Flexibility = 1;
enum eAnalyze{AllHistory,RecentBars,LastCandle};
input eAnalyze AnalyzeBars = LastCandle;
input int INP_Predict = 30;
input int INP_avrg = 3;
int avrg = INP_avrg;
//---
int sWindow = 0;
int sTopK = 0;
int bars = 0;
int predict = 0;
//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
  {
//--- indicator buffers mapping
   SetIndexBuffer(0,mBuffer,INDICATOR_DATA);
   //---
   sWindow = INP_Period;
   if(sWindow<3) sWindow=3;
   
   sTopK = INP_Flexibility;
   if(sTopK<1) {sTopK=1;}
   if(sTopK>sWindow) {sTopK=sWindow;}
   
   predict = INP_Predict;
   if(predict<0){predict=0;}
   PlotIndexSetInteger(0,PLOT_SHIFT,predict);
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
   if(AnalyzeBars == LastCandle){
      double tPrice[];
      double tMBuffer[];
      bars=1+sTopK+1*sWindow+predict;
      //static int batch = 1+sTopK+1*sWindow;
      //---
      if(rates_total<bars || ChartGetInteger(0, CHART_VISIBLE_BARS) < bars){return(rates_total);}
      bars = MathMax(bars,(int)ChartGetInteger(0, CHART_VISIBLE_BARS));
      //---
      static bool firsRun = true;
      if(firsRun){
         //---
         //Comment(rates_total);
         ArrayCopy(tPrice,price,0,rates_total-bars,1);
         xRow = CRowDouble(tPrice);
         ssa.SSAAddSequence(sModel, xRow, 1);
         ssa.SSAAnalyzeSequence(sModel, xRow, 1,trendRow, noiseRow);
         trendRow.ToArray(tMBuffer);
         ArrayCopy(mBuffer,tMBuffer,rates_total-bars-predict,0,1);
         //---
         
         for(int i=rates_total-bars+1; i<rates_total; i++){
            ssa.SSAAppendPointAndUpdate(sModel, price[i], 1);
            ssa.SSAAnalyzeLast(sModel,1,trendRow,noiseRow);
            trendRow.ToArray(tMBuffer);
            mBuffer[i-predict] = tMBuffer[0];
         }
         //---
         PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,rates_total-(bars-sWindow));
         firsRun=false;
         ArrayFree(tMBuffer);
         return(rates_total);
      }
      else{
         ssa.SSAAppendPointAndUpdate(sModel, price[rates_total-1], 1);
         ssa.SSAAnalyzeLast(sModel,1,trendRow,noiseRow);
         trendRow.ToArray(tMBuffer);
         mBuffer[rates_total-1-predict] = tMBuffer[0];
         if(predict>0){
            double tempPredict[];
            if(avrg==0)
               ssa.SSAForecastLast(sModel,predict,trendRow); // (CSSAModel &s,int nticks,CRowDouble &trend)
            if(avrg>0)
               ssa.SSAForecastAvgLast(sModel,avrg,predict,trendRow); // (CSSAModel &s,int m,int nticks,CRowDouble &trend) nticks>=1 m>=1 
            trendRow.ToArray(tempPredict);
            for(int i=0; i<predict; i++)
               mBuffer[rates_total-1-predict +i + 1] = tempPredict[i];
         }
      }
      //---
      return(rates_total);
  }
   //---
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
