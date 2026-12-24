
//+------------------------------------------------------------------+
//|                                                     TickTEMA.mq5 | 
//|                               Copyright 2025, Your Name/Company. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright   "Copyright 2025, Your Name/Company."
#property link        "https://www.mql5.com"
#property version     "1.00"
#property description "Tick-based Triple Moving Average"

//--- indicator settings
#property indicator_chart_window
#property indicator_buffers 1 
#property indicator_plots   1
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrDodgerBlue
#property indicator_style1  STYLE_SOLID
#property indicator_width1  1

enum mode {SMA,TEMA};

//--- input parameters
input int InpPeriodMA=2000;
input mode Mod = SMA;
double maperiod = (double)InpPeriodMA;
double    MABuffer[];

//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
void OnInit()
{
   SetIndexBuffer(0,MABuffer,INDICATOR_DATA);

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
   if(Mod==SMA){
       static double ma = price[rates_total-1];
       ma = ma*(maperiod-1)/maperiod + price[rates_total-1]/maperiod ;
       
       static int counter = 0;
       if(counter<=maperiod){
          counter ++;
          return(0);
       }
       
       MABuffer[rates_total-1] = ma;
       static bool draw = false;
       if(draw==false){
          draw=true;
          PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,rates_total);
       }
   }
//---

   if(Mod==TEMA){
       static double ema1_tick = price[rates_total-1];
       static double ema2_tick = price[rates_total-1];
       static double ema3_tick = price[rates_total-1];
       static double tema_tick = 0;
       
       ema1_tick = ema1_tick * (maperiod - 1) / maperiod + price[rates_total-1] / maperiod;
       ema2_tick = ema2_tick * (maperiod - 1) / maperiod + ema1_tick / maperiod;
       ema3_tick = ema3_tick * (maperiod - 1) / maperiod + ema2_tick / maperiod;
       tema_tick = (3 * ema1_tick) - (3 * ema2_tick) + ema3_tick;
       
       static int counter = 0;
       if(counter<=maperiod){
          counter ++;
          return(0);
       }
       MABuffer[rates_total-1] = tema_tick;
       static bool draw = false;
       if(draw==false){
          draw=true;
          PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,rates_total);
       }
   }
//---
   return(rates_total);
}
//+------------------------------------------------------------------+

