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

input double TP_SL_RATIO = 2;
input double MAX_LOSS = 5;
input bool OpenBuy = true;
input bool OpenSell = true;

ENUM_TIMEFRAMES timeframe = PERIOD_M30;
uint MIN_GAP_POINT = 2;

struct EnteryTimes{string sym; int h; int m; bool ok;} entery_times[];
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+

int OnInit()
  {
   ArrayResize(entery_times,5,0);
   
   entery_times[0].sym = "AUDJPY";
   entery_times[0].h = 15;
   entery_times[0].m = 30;
   entery_times[0].ok = false;
   
   entery_times[1].sym = "CADJPY";
   entery_times[1].h = 2;
   entery_times[1].m = 30;
   entery_times[1].ok = false;
   
   entery_times[2].sym = "EURJPY";
   entery_times[2].h = 15;
   entery_times[2].m = 30;
   entery_times[2].ok = false;
   
   entery_times[3].sym = "USDJPY";
   entery_times[3].h = 4;
   entery_times[3].m = 0;
   entery_times[3].ok = false;
   
   entery_times[4].sym = "USDJPY";
   entery_times[4].h = 3;
   entery_times[4].m = 0;
   entery_times[4].ok = false;
   
//---
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
//--- destroy timer
   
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

   if(!CheckTime()) return;
//---
   for(int i=0; i<(int)entery_times.Size(); i++){
      if(entery_times[i].ok == true) {
         if(OpenBuy) openBuyTrade(entery_times[i].sym);
         if(OpenSell) openSellTrade(entery_times[i].sym);
      }
   }
//---

  }
//+------------------------------------------------------------------+
bool CheckTime()
  {
   bool time_ok = false;

   
   MqlDateTime now;
   TimeToStruct(iTime(_Symbol,PERIOD_CURRENT,1),now);
   
   for(int i=0; i<(int)entery_times.Size(); i++){
      if(now.hour==entery_times[i].h && now.min==entery_times[i].m) {entery_times[i].ok = true; time_ok = true;}
         else entery_times[i].ok = false;
   }
   
   return(time_ok);
  }
//+------------------------------------------------------------------+
void openBuyTrade(string sym){
   double close_price = iClose(sym,timeframe,1);
   double high_price = iHigh(sym,timeframe,2);
   double low_price = iLow(sym,timeframe,2);  
   double sl = 0;
   double tp = 0;
   double enter_pice =0;
   double sl_points =0;
   double tp_points =0;
   double lot_size =0;
   
   
   double points = SymbolInfoDouble(sym,SYMBOL_POINT);
   int digits = (int)SymbolInfoInteger(sym,SYMBOL_DIGITS);
   
   if(close_price < low_price - (double)MIN_GAP_POINT*points 
   //&& PositionsTotal()==0
   ){
      enter_pice = SymbolInfoDouble(sym,SYMBOL_ASK);
      sl = low_price;
      sl_points = (int)((enter_pice - sl)/points);
      tp_points = (int)(TP_SL_RATIO*sl_points);
      lot_size = MAX_LOSS/sl_points;
      
      sl = NormalizeDouble(sl,digits);
      tp = NormalizeDouble(tp,digits);
      lot_size = ((double)((int)(lot_size/SymbolInfoDouble(sym,SYMBOL_VOLUME_MIN))))*SymbolInfoDouble(sym,SYMBOL_VOLUME_MIN);
      trade.Buy(lot_size,sym,SymbolInfoDouble(sym,SYMBOL_ASK),SymbolInfoDouble(sym,SYMBOL_BID)-sl_points*points, SymbolInfoDouble(sym,SYMBOL_ASK)+tp_points*points,"buy");
   }

}
//+------------------------------------------------------------------+
void openSellTrade(string sym){
   double close_price = iClose(sym,timeframe,1);
   double high_price = iHigh(sym,timeframe,2);
   double low_price = iLow(sym,timeframe,2);  
   double sl = 0;
   double tp = 0;
   double enter_pice =0;
   double sl_points =0;
   double tp_points =0;
   double lot_size =0;
   
   
   double points = SymbolInfoDouble(sym,SYMBOL_POINT);
   int digits = (int)SymbolInfoInteger(sym,SYMBOL_DIGITS);
   
   if(close_price < low_price - (double)MIN_GAP_POINT*points 
   //&& PositionsTotal()==0
   ){
      enter_pice = SymbolInfoDouble(sym,SYMBOL_BID);
      sl = high_price;
      sl_points = (int)((sl - enter_pice)/points);
      tp_points = (int)(TP_SL_RATIO*sl_points);
      lot_size = MAX_LOSS/sl_points;
      
      sl = NormalizeDouble(sl,digits);
      tp = NormalizeDouble(tp,digits);
      lot_size = ((double)((int)(lot_size/SymbolInfoDouble(sym,SYMBOL_VOLUME_MIN))))*SymbolInfoDouble(sym,SYMBOL_VOLUME_MIN);
      trade.Sell(lot_size,sym,SymbolInfoDouble(sym,SYMBOL_BID),SymbolInfoDouble(sym,SYMBOL_ASK)+sl_points*points, SymbolInfoDouble(sym,SYMBOL_BID)-tp_points*points,"sell");
   }

}
