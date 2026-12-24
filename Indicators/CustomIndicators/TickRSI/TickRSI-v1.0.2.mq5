
//+------------------------------------------------------------------+
//|                                                      TickRSI.mq5 |
//|                               Copyright 2025, Your Name/Company. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright   "Copyright 2025, Your Name/Company."
#property link        "https://www.mql5.com"
//#property version     "1.00"
#property description "Tick-based Relative Strength Index"

//--- indicator settings
#property indicator_separate_window
//#property indicator_minimum 0
//#property indicator_maximum 100
//#property indicator_level1 30
//#property indicator_level2 50
//#property indicator_level3 70
#property indicator_level3 0
#property indicator_buffers 1 // Only one buffer for TickRSI itself
#property indicator_plots   1
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrDodgerBlue
#property indicator_style1  STYLE_SOLID
#property indicator_width1  1

//--- input parameters
input int InpPeriodMA=2000;
double maperiod = (double)InpPeriodMA;
double    RSIBuffer[];

//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
void OnInit()
{
   SetIndexBuffer(0,RSIBuffer,INDICATOR_DATA);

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
   static double rais = 0;
   static double fal = 0;
   
   static double last_price = price[rates_total-1];
   double current_price = price[rates_total-1];
   double diff = current_price - last_price;
   last_price = current_price;
   //---
   rais = 0;
   fal = 0;
   if(diff>0){rais = diff;}
   if(diff<0){fal = -diff;}
   
   static double ma_rais = 0;
   static double ma_fal = 0;
   
   ma_rais = ma_rais*(maperiod-1)/maperiod + rais/maperiod ;
   ma_fal = ma_fal*(maperiod-1)/maperiod + fal/maperiod ;
   
   
   double rsi = 0;
   if(ma_fal!=0)
      rsi = 100 - 100/(1+ ma_rais/ma_fal) - 50;
   
   static double ma_rsi =0;
   ma_rsi = ma_rsi*(maperiod-1)/maperiod + rsi/maperiod ;
//---
   static int counter = 0;
   if(counter<=maperiod){
      counter ++;
      return(0);
   }
   
   RSIBuffer[rates_total-1] = ma_rsi;
   
   static bool draw = false;
   if(draw==false){
      draw=true;
      PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,rates_total);
   }
//---
   return(rates_total);
}
//+------------------------------------------------------------------+

