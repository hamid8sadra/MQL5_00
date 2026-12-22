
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
//#property indicator_maximum 100
//#property indicator_minimum -100
#property indicator_buffers 2 
#property indicator_plots   1
#property indicator_type1   DRAW_COLOR_LINE
#property indicator_color1  clrDodgerBlue,clrOrangeRed,clrYellow
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2

enum mode {SMA,TEMA,AMA1,AMA};

//--- input parameters
input int InpPeriodMA=2000;
input mode Mod = AMA;
double maperiod = (double)InpPeriodMA;
double    MABuffer[];
double    SlopBuffer[];
//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
void OnInit()
{
    SetIndexBuffer(0,MABuffer,INDICATOR_DATA);
    SetIndexBuffer(1,SlopBuffer,INDICATOR_COLOR_INDEX);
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
       SlopBuffer[rates_total-1] = SlopSMA0(ma);
       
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
       SlopBuffer[rates_total-1] = SlopSMA0(tema_tick);
       static bool draw = false;
       if(draw==false){
          draw=true;
          PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,rates_total);
       }
   }
//---
   if(Mod==AMA1){
      static double ER = 1; // Efficiency Ratio
      static double sum;
      static double usum;
      static double FastSC = maperiod / M_E ;
      static double SlowSC = maperiod * M_E ;
      static double SC = maperiod;
      static double last_price = price[rates_total-1];
      static double new_price = price[rates_total-1];
      static double ama = price[rates_total-1];
      static double price_diff = 0 ;
      
      new_price = price[rates_total-1];
      price_diff = new_price - last_price;
      last_price = new_price;
      
      if(price_diff==0){
         return(prev_calculated);
      }
      
      sum = sum * (maperiod - 1) / maperiod + price_diff / maperiod;
      if(price_diff>0)
         usum = usum * (maperiod - 1) / maperiod + price_diff / maperiod;
      else
         usum = usum * (maperiod - 1) / maperiod - price_diff / maperiod;
      
      if(usum!=0){
         ER = sum / usum ;
         SC = SlowSC - (SlowSC - FastSC)*ER;
      }
      else{
         SC = maperiod;
      }
      
      ama = ama * (SC - 1) / SC + price[rates_total-1] / SC;
      
       MABuffer[rates_total-1] = ama;
       SlopBuffer[rates_total-1] = SlopSMA0(ama);
       
       static int counter = 0;
       if(counter<=maperiod){
          counter ++;
          return(0);
       }
       static bool draw = false;
       if(draw==false){
          draw=true;
          PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,rates_total);
       }
   }
   
//---
   if(Mod==AMA){
      static MqlTick currentTick;
      static double last_price = EMPTY_VALUE;
      static double ama_value = EMPTY_VALUE;
      static double sum_diff = 0;
      static double sum_abs_diff = 0;
      
      
      static double SlowSC = maperiod * (M_E*M_E);
      static double BaseSC = maperiod;
      static double FastSC = maperiod / (M_E*M_E);
      

      
      if (!SymbolInfoTick(_Symbol, currentTick))
         return(prev_calculated);
      
      //double new_price = currentTick.bid;
      double new_price = SymbolInfoDouble(_Symbol,SYMBOL_BID);
      
      if (last_price == EMPTY_VALUE){
         last_price = new_price;
         ama_value = new_price;
         return(rates_total);
      }
      
      if (new_price == last_price)
         return(rates_total);
      
      double price_diff = (new_price - last_price)*100;
      last_price = new_price;
      
      sum_diff = sum_diff * (BaseSC - 1) / BaseSC + price_diff / BaseSC;
      sum_abs_diff = sum_abs_diff * (BaseSC - 1) / BaseSC + MathAbs(price_diff) / BaseSC;
      
      double ER;
      double SC;
      
      if(sum_abs_diff != 0){
         ER = sum_diff / sum_abs_diff ;
         SC = SlowSC - (SlowSC - FastSC) * ER;
      }
      else{SC = BaseSC;}
      
      ama_value = ama_value * (SC - 1) / SC + new_price / SC;

      

      
      
       static int tick_counter = 0;
       if(tick_counter<=SlowSC){
          tick_counter ++;
          return(prev_calculated);
       }
       //---
       
      MABuffer[rates_total-1] = ama_value;
      SlopBuffer[rates_total-1] = SlopSMA0(ama_value);
       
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

int SlopSMA0(const double inp_ma){

   static double slop_period = maperiod / (M_E*M_E);
   static double hist_period = maperiod * (M_E*M_E);
   static double last_ma = inp_ma;
   static double slop = 0;
   int col = 0;

   double diff = inp_ma-last_ma;
   last_ma = inp_ma;
   
   slop = slop * (slop_period - 1) / slop_period + diff / slop_period;
   
   static double avg_slop = 0;
   avg_slop = avg_slop * (hist_period - 1) / hist_period + MathAbs(slop) / hist_period;
   
   static double min_slop = 0;
   
   
   if(slop>0){col=0;}
   if(slop<0){col=1;}
   if(MathAbs(slop)<avg_slop*0.6){col=2;}
   
   
return(col);
}

//+------------------------------------------------------------------+

int SlopSMA(const double inp_ma){

   static double slop_period = MathMax(maperiod/10,2);
   static double last_ma = inp_ma;
   static double slop = 0;
   
   double new_ma = inp_ma;
   double diff = new_ma-last_ma;
   slop = slop * (slop_period - 1) / slop_period + diff / slop_period;
   
   int col = 0;
   if(slop<0){col=1;}
   last_ma = new_ma;
return(col);
}


//+------------------------------------------------------------------+

int SlopSMA2(const double inp_ma){

   static double slop_period = MathMax(maperiod/10,2);
   static double last_ma = inp_ma;
   static double slop1 = 0;
   static double slop2 = 0;
   static double slop3 = 0;
   static double slop = 0;
   double new_ma = inp_ma;
   double diff = new_ma-last_ma;
   
   slop1 = slop1 * (slop_period - 1) / slop_period + diff / slop_period;
   slop2 = slop2 * (slop_period - 1) / slop_period + slop1 / slop_period;
   slop3 = slop3 * (slop_period - 1) / slop_period + slop2 / slop_period;
   slop = (3 * slop1) - (3 * slop2) + slop3;
   
   int col = 0;
   if(slop<0){col=1;}
   last_ma = new_ma;
return(col);
}



















