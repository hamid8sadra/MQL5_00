//+------------------------------------------------------------------+
//|                                                       testEA.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
//---
#include "SignalClass_MA.mqh"
#include "PositionsClass_PullBack.mqh"
SignalClass_MA *SignalMA;

PositionsClass_PullBack *PositionsPullBack;
int tradeBar = 1;
SignalStruct tempSignal;
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
   SignalMA = new SignalClass_MA();
   tempSignal = SignalMA.init("MA14",_Symbol,_Point,_Digits,123,PERIOD_CURRENT,false,14);
   PositionsPullBack = new PositionsClass_PullBack();
   PositionsPullBack.init("PullBack",1000,0.01,tempSignal,false);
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
   tempSignal = SignalMA.Check(false);
   if(tempSignal.status == newSignal)
      PositionsPullBack.receive(tempSignal);
   PositionsPullBack.recordEquity(PERIOD_M15);
   Comment(
      "\naccount: ",ArraySize(PositionsPullBack.account),
      "\nsignals: ",ArraySize(PositionsPullBack.signals)
   );
  }
//+------------------------------------------------------------------+
//| Expert new candle function                                       |
//+------------------------------------------------------------------+
void OnNewCandle()
  {

      //---
      
  }
//+------------------------------------------------------------------+
