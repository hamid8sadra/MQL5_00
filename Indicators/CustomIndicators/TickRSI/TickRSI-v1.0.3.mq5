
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
#property indicator_buffers 2 // Only one buffer for TickRSI itself
#property indicator_plots   2
#property indicator_level1 0

#property indicator_type1   DRAW_LINE
#property indicator_color1  clrRed
#property indicator_style1  STYLE_SOLID
#property indicator_width1  1


#property indicator_type2   DRAW_LINE
#property indicator_color2  clrDodgerBlue
#property indicator_style2  STYLE_SOLID
#property indicator_width2  2

//--- input parameters
input int InpPeriodRSI=10; // RSI
input int InpPeriodTEMA=2; // TEMA
input bool InpShowRSI = true;
//---
double base = 100;
double step = MathPow(M_E,0.5);
double maperiod = base*MathPow(step,(double)InpPeriodRSI);
double maperiod2 = base*MathPow(step,(double)InpPeriodTEMA);
double    RSIBuffer[];
double    TEMABuffer[];

//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
void OnInit()
{
   SetIndexBuffer(0,RSIBuffer,INDICATOR_DATA);
   SetIndexBuffer(1,TEMABuffer,INDICATOR_DATA);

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
   
   static double ema1_rais = 0;
   static double ema2_rais = 0;
   static double ema3_rais = 0;
   static double tema_rais = 0;
   
   ema1_rais = ema1_rais * (maperiod - 1) / maperiod + rais / maperiod;
   ema2_rais = ema2_rais * (maperiod - 1) / maperiod + ema1_rais / maperiod;
   ema3_rais = ema3_rais * (maperiod - 1) / maperiod + ema2_rais / maperiod;
   tema_rais = (3 * ema1_rais) - (3 * ema2_rais) + ema3_rais;
   
   static double ema1_fal = 0;
   static double ema2_fal = 0;
   static double ema3_fal = 0;
   static double tema_fal = 0;
   
   ema1_fal = ema1_fal * (maperiod - 1) / maperiod + fal / maperiod;
   ema2_fal = ema2_fal * (maperiod - 1) / maperiod + ema1_fal / maperiod;
   ema3_fal = ema3_fal * (maperiod - 1) / maperiod + ema2_fal / maperiod;
   tema_fal = (3 * ema1_fal) - (3 * ema2_fal) + ema3_fal;
   
   double rsi = 0;
   
   if(tema_fal!=0)
      rsi = 100 - 100/(1+ tema_rais/tema_fal) - 50;
   
   
   static double ema1_rsi = 0;
   static double ema2_rsi = 0;
   static double ema3_rsi = 0;
   static double tema_rsi = 0;
   
   ema1_rsi = ema1_rsi * (maperiod2 - 1) / maperiod2 + rsi / maperiod2;
   ema2_rsi = ema2_rsi * (maperiod2 - 1) / maperiod2 + ema1_rsi / maperiod2;
   ema3_rsi = ema3_rsi * (maperiod2 - 1) / maperiod2 + ema2_rsi / maperiod2;
   tema_rsi = (3 * ema1_rsi) - (3 * ema2_rsi) + ema3_rsi;
//---

//---
   static int counter = 0;
   if(counter<=MathMax(maperiod,maperiod2)){
      counter ++;
      return(0);
   }
   
   if(InpShowRSI)
      RSIBuffer[rates_total-1] = rsi;
   TEMABuffer[rates_total-1] = tema_rsi;
   
   static bool draw = false;
   if(draw==false){
      draw=true;
      PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,rates_total);
      PlotIndexSetInteger(1,PLOT_DRAW_BEGIN,rates_total);
   }
//---
   return(rates_total);
}
//+------------------------------------------------------------------+
