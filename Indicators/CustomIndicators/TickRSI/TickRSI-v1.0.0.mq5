//+------------------------------------------------------------------+
//|                                                      TickRSI.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#property indicator_separate_window
//#property indicator_minimum 0
//#property indicator_maximum 100
#property indicator_buffers 2
#property indicator_plots   2
//--- plot TickRSI
#property indicator_label1  "TickRSI"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrRed
#property indicator_style1  STYLE_SOLID
#property indicator_width1  1
//--- plot MAonRSI
#property indicator_label2  "MAonRSI"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrBlue
#property indicator_style2  STYLE_SOLID
#property indicator_width2  1
//---
#property indicator_level1 50
//--- indicator buffers
double         TickRSIBuffer[];
double         MAonRSIBuffer[];
//---
input int period1 = 14;
input int period2 = 5000; // not used yet
//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
  {
//--- indicator buffers mapping
   SetIndexBuffer(0,TickRSIBuffer,INDICATOR_DATA);
   SetIndexBuffer(1,MAonRSIBuffer,INDICATOR_DATA);
   
//---
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Custom indicator iteration function                              |
//+------------------------------------------------------------------+
int OnCalculate(const int32_t rates_total,
                const int32_t prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int32_t &spread[])
  {
//---
   MqlTick tick;
   SymbolInfoTick(Symbol(),tick);
   static double last_bid=0;
   static double new_bid=0;
   new_bid = tick.bid;
   if(last_bid==0){last_bid=new_bid;return(0);}
   //---
   double new_rais=0;
   double new_fall=0;
   
   if(new_bid>last_bid){new_rais=new_bid-last_bid;}
   if(new_bid<last_bid){new_fall=last_bid-new_bid;}
   last_bid=new_bid;
   
   static int tick_counter=0;
   if(tick_counter<MathMax(period1,period2)){tick_counter++;return(0);}
   //---
   static double rais_ma=0;
   static double fall_ma=0;
   
   rais_ma = rais_ma*(period1-1)/period1 + new_rais/period1;
   fall_ma = fall_ma*(period1-1)/period1 + new_fall/period1;
   
   //Comment(
   //"\nrais_ma: ",rais_ma,
   //"\nfall_ma: ",fall_ma,
   //"\nrais/fall: ",rais_ma/fall_ma,
   //"");
   
   double tick_rsi=100;
   if(fall_ma!=0){tick_rsi = 100 - (100/(1+ rais_ma/fall_ma));}
   
   static double rsi_ma=0;
   rsi_ma = rsi_ma*(period2-1)/period2 + tick_rsi/period2;
   //---
   static int tick_counter2=0;
   if(tick_counter2<MathMax(period1,period2)){tick_counter2++;return(0);}
   //---
   
   TickRSIBuffer[rates_total-1]=50;
   MAonRSIBuffer[rates_total-1]=rsi_ma;
   
   static int draw_begin = 0;
   if(draw_begin==0){
      draw_begin=rates_total;
      //PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,draw_begin);
      PlotIndexSetInteger(1,PLOT_DRAW_BEGIN,draw_begin);
   }
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
//| Timer function                                                   |
//+------------------------------------------------------------------+
void OnTimer()
  {
//---

  }
//+------------------------------------------------------------------+
