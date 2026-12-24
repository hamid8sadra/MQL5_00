//+------------------------------------------------------------------+
//|                                      MatrixRegression-V01.00.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#property indicator_chart_window

#property indicator_chart_window
#property indicator_buffers 2
#property indicator_plots   2

//--- plot m
#property indicator_label1  "middle"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrLimeGreen
#property indicator_style1  STYLE_SOLID
#property indicator_width1  3

//--- plot p
#property indicator_label2  "predict"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrLimeGreen
#property indicator_style2  STYLE_SOLID
#property indicator_width2  3


//--- input parameters
input int      inp_bars = 200;             // Channel length, bars
input int      inp_nextBars = 50;          // Extrapolate for N bars

int      bars = inp_bars;
int      nextBars = inp_nextBars;

//--- indicator buffers
double         mBuffer[];
double         pBuffer[];
//---
double   stepSize = M_E;
int      steps = 5;
int maHandles[];
//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
  {
//--- indicator buffers mapping, buffers are accessible from EA
   SetIndexBuffer(0,mBuffer, INDICATOR_DATA);
   SetIndexBuffer(1,pBuffer, INDICATOR_DATA);
   
   PlotIndexSetInteger(0, PLOT_SHIFT, nextBars);
   PlotIndexSetInteger(1, PLOT_SHIFT, nextBars);
   
    //Validate input parameters
   if(bars<5) bars =5;
   if(nextBars<1) nextBars =1;
   
   ArrayResize(maHandles,steps,0);
   for(int i=0; i<steps; i++)
      maHandles[i] = iMA(_Symbol,PERIOD_CURRENT,(int)MathPow(stepSize,i),0,MODE_EMA,PRICE_WEIGHTED);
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
//---
   //ArraySetAsSeries(pBuffer,true);
   //mBuffer[rates_total-1]=price[rates_total-1];
   pBuffer[rates_total-1-nextBars]=price[rates_total-1];
   // Set plot draw begin
   PlotIndexSetInteger(0, PLOT_DRAW_BEGIN, rates_total - bars - nextBars - 1);
   PlotIndexSetInteger(1, PLOT_DRAW_BEGIN, rates_total - bars - nextBars - 1);
   printf("");
   predict(pBuffer,rates_total);
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
void predict(double &predicArray[],const int rates_total)
{
   matrix aMatrix;
   matrix bMatrix;
   matrix xMatrix;
   matrix pMatrix;
   vector tempCol;
   vector tempRow;
   vector tempPrd;
   aMatrix.Resize(bars,steps,0);
   bMatrix.Resize(bars,steps,0);
   xMatrix.Resize(steps,steps,0);
   pMatrix.Resize(nextBars,steps);
   
   for(int i=0; i<steps; i++){
      tempCol.CopyIndicatorBuffer(maHandles[i],0,0,bars);
      aMatrix.Col(tempCol,i);
      tempCol.CopyIndicatorBuffer(maHandles[i],0,1,bars);
      bMatrix.Col(tempCol,i);
   }
   matrix bt_b = ((bMatrix.Transpose()).MatMul(bMatrix));
   matrix bt_b_inv = bt_b.Inv();
   matrix bt_a = (bMatrix.Transpose()).MatMul(aMatrix);
   xMatrix = bt_b_inv.MatMul(bt_a);
   
   tempRow = aMatrix.Row(0);
   tempPrd = tempRow.MatMul(xMatrix);
   pMatrix.Row(tempPrd,0);
   printf("");
   
   for(int i=1; i<nextBars; i++){
      tempRow = pMatrix.Row(i-1);
      tempPrd = tempRow.MatMul(xMatrix);
      //tempPrd = tempRow.MatMul(xMatrix);
      pMatrix.Row(tempPrd,i);
   }
   printf("");
   for(int i=0; i<nextBars; i++)
      predicArray[rates_total-nextBars+i]=pMatrix[nextBars-1-i][0];
}