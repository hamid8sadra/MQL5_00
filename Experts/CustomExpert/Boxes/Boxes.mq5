//+------------------------------------------------------------------+
//|                                                        Boxes.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#include "Boxes.mqh"
BoxDraw* Box;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
//---
   int handle = iRSI(_Symbol,PERIOD_CURRENT,14,PRICE_CLOSE);
   Box = new BoxDraw(handle,15,0,5,MODE_SMMA,60,40,true,clrRed);
//---
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
//---
   Box.Ontick();
  }
//+------------------------------------------------------------------+
