//+------------------------------------------------------------------+
//|                                                         test.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
//---
   enum mode {SMA,TEMA};
   
   string TickMA1 = "CustomIndicators/TickMA2/TickMA-v1.0.2 SMA-TEMA.ex5";
   int handle1= iCustom(_Symbol,PERIOD_CURRENT,TickMA1  ,2000  ,SMA );
   
   string TickMA2 = "CustomIndicators/TickMA2/TickMA-v1.0.3.ex5";
   int handle2= iCustom(_Symbol,PERIOD_CURRENT,TickMA2  ,2000  ,SMA );
   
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
