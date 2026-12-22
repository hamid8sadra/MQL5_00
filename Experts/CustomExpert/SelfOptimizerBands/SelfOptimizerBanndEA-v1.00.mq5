//+------------------------------------------------------------------+
//|                                   SelfOptimizerBanndEA-v1.00.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"

string indicator_path = "SelfOptimizerBands-v4.04.ex5";
int handle_up, handle_md,handle_dn;
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
//---
   handle_up = iCustom(_Symbol,PERIOD_CURRENT,indicator_path,
   5,1,240,0.1,15,false,false,PRICE_HIGH);
   handle_md = iCustom(_Symbol,PERIOD_CURRENT,indicator_path,
   5,1,240,0.1,15,false,false,PRICE_CLOSE);
   handle_dn = iCustom(_Symbol,PERIOD_CURRENT,indicator_path,
   5,1,240,0.1,15,false,false,PRICE_LOW);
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
