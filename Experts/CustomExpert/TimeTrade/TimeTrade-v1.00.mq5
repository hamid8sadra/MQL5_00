//+------------------------------------------------------------------+
//|                                              TimeTrade-v1.00.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#include <Trade/Trade.mqh>
CTrade trade;
//---
input uint HOURE = 16;
input uint MINUTE = 30;
input uint MIN_GAP_POINT = 2;
input double TP_SL_RATIO = 2;
input double MAX_LOSS = 50;



//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+

int OnInit()
  {
//--- create timer
   EventSetTimer(60);
   
//---
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
//--- destroy timer
   EventKillTimer();
   
  }
//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
//---
   static datetime last_time = iTime(_Symbol,PERIOD_CURRENT,0);
   if(last_time == iTime(_Symbol,PERIOD_CURRENT,0) || iTime(_Symbol,PERIOD_CURRENT,0)==0) return;
   last_time = iTime(_Symbol,PERIOD_CURRENT,0);
//---
   MqlDateTime now;
   TimeToStruct(iTime(_Symbol,PERIOD_CURRENT,1),now);
   if(now.hour!=HOURE || now.min!=MINUTE) return;
 
 Print("TimeLocal(): ",TimeToString(TimeLocal()),"TimeCurrent():", TimeToString(TimeCurrent()));
//---
   double close_price = iClose(_Symbol,PERIOD_CURRENT,1);
   double high_price = iHigh(_Symbol,PERIOD_CURRENT,2);
   double low_price = iLow(_Symbol,PERIOD_CURRENT,2);  
   double sl = 0;
   double tp = 0;
   double enter_pice =0;
   double sl_points =0;
   double tp_points =0;
   double lot_size =0;
    
//---
   if(close_price < low_price - (double)MIN_GAP_POINT*_Point 
   //&& PositionsTotal()==0
   ){
      enter_pice = SymbolInfoDouble(_Symbol,SYMBOL_BID);
      sl = high_price;
      sl_points = (int)((sl - enter_pice)/_Point);
      tp_points = (int)(TP_SL_RATIO*sl_points);
      lot_size = MAX_LOSS/sl_points;
      
      sl = NormalizeDouble(sl,_Digits);
      tp = NormalizeDouble(tp,_Digits);
      lot_size = ((double)((int)(lot_size/SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN))))*SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
      trade.Sell(lot_size,_Symbol,SymbolInfoDouble(_Symbol,SYMBOL_BID),SymbolInfoDouble(_Symbol,SYMBOL_ASK)+sl_points*_Point, SymbolInfoDouble(_Symbol,SYMBOL_BID)-tp_points*_Point,"sell");
   }
//---
   if(close_price > high_price + (double)MIN_GAP_POINT*_Point 
   //&& PositionsTotal()==0
   ){
      enter_pice = SymbolInfoDouble(_Symbol,SYMBOL_ASK);
      sl = low_price;
      sl_points = (int)((enter_pice - sl)/_Point);
      tp_points = (int)(TP_SL_RATIO*sl_points);
      lot_size = MAX_LOSS/sl_points;
      
      sl = NormalizeDouble(sl,_Digits);
      tp = NormalizeDouble(tp,_Digits);
      lot_size = ((double)((int)(lot_size/SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN))))*SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
      trade.Buy(lot_size,_Symbol,SymbolInfoDouble(_Symbol,SYMBOL_ASK),SymbolInfoDouble(_Symbol,SYMBOL_BID)-sl_points*_Point, SymbolInfoDouble(_Symbol,SYMBOL_ASK)+tp_points*_Point,"buy");
   }
//---

  }
//+------------------------------------------------------------------+
//| Timer function                                                   |
//+------------------------------------------------------------------+
void OnTimer()
  {
//---
   
  }
//+------------------------------------------------------------------+
