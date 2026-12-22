//+------------------------------------------------------------------+
//|                                             TickMA_EA-v01.00.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"

enum mode {quaintile=0,percentile=1,mean=2,median=3};

//--- input parameters
input mode inp_Mod1 = mean;
input int inp_level1 = 50;
input int inp_PeriodTune1=7;
input int shift1 =0;
input mode inp_Mod2 = mean;
input int inp_level2 = 50;
input int inp_PeriodTune2=7;
input int shift2 =0;
//---

string TickMA = "CustomIndicators/TickMA/TickMA-v01.04.ex5";

color pallet[] = {clrDodgerBlue,clrLimeGreen,clrOrangeRed};

int handle1 ,handle2 ,handle3 ,handle4 ,handle5 ,handle6 ,handle7 ;
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
//---
   //iCustom(_Symbol,PERIOD_CURRENT,TickMA  ,quaintile  ,90   ,7 ,0,clrBlue);
   //iCustom(_Symbol,PERIOD_CURRENT,TickMA  ,quaintile  ,50   ,7 ,0,clrBlue);
   iCustom(_Symbol,PERIOD_CURRENT,TickMA  ,inp_Mod1  ,inp_level1   ,inp_PeriodTune1 ,shift1,clrBlue);
   
   //iCustom(_Symbol,PERIOD_CURRENT,TickMA  ,quaintile  ,90   ,5 ,0,clrRed);
   //iCustom(_Symbol,PERIOD_CURRENT,TickMA  ,quaintile  ,50   ,5 ,0,clrRed);
   iCustom(_Symbol,PERIOD_CURRENT,TickMA  ,inp_Mod2  ,inp_level2   ,inp_PeriodTune2 ,shift2,clrRed);
//---
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
//---
   
  }
//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
//---
   
  }
//+------------------------------------------------------------------+
