//+------------------------------------------------------------------+
//|                                                   RSI_EA.mq5 |
//|                                             Copyright 2025, MetaQuotes Software Corp. |
//|                                                   https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Software Corp."
#property link      "https://www.mql5.com"
#property version   "1.00"
#property description "Expert Advisor based on RSI indicator"

#include <Trade/Trade.mqh>

//--- Input parameters gbp - eur

input int      InpRSIPeriod   = 9;
input int      InpSMAPeriod   = 60;
input int      InpATRPeriod   = 140; 
input double TP = 2;
input double SL = 0.1;
input double gap = 0.5;
input double LotSize = 0.1;
int rsihandle=0, smahandle=0, atrhandle=0;
double rsi_array[],atr_array[];
//--- Global variables
CTrade         trade;          // Trade object for sending orders


//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
   rsihandle = iRSI(_Symbol, PERIOD_CURRENT, InpRSIPeriod, PRICE_CLOSE);
   atrhandle = iATR(_Symbol, PERIOD_CURRENT, InpATRPeriod);
   smahandle = iMA(_Symbol, PERIOD_CURRENT, InpSMAPeriod, 0, MODE_SMA, rsihandle); // SMA on RSI values
   trade.SetDeviationInPoints(100);
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   Print("RSI Expert Advisor deinitialized. Reason: ", reason);
  }

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
   static datetime time =TimeCurrent();
   if(time == iTime(_Symbol,PERIOD_CURRENT,0))
      return;
   time == iTime(_Symbol,PERIOD_CURRENT,0);
   //---
   MqlTick tick;
   SymbolInfoTick(_Symbol,tick);
   if(tick.ask - tick.bid > 4)
      return;
   //--- Get the current RSI value
   CopyBuffer(smahandle,0,0,1,rsi_array);
   CopyBuffer(atrhandle,0,0,1,atr_array);
   double rsi_value = rsi_array[0];
   double atr_value = atr_array[0];
   
   double tp = NormalizeDouble(TP*atr_value,Digits());
   double sl = NormalizeDouble(SL*atr_value,Digits());
   
   if(rsi_value>50+gap){
      if(PositionsTotal()==0){ trade.Buy(LotSize,_Symbol,0,SymbolInfoDouble(_Symbol,SYMBOL_ASK)-sl,SymbolInfoDouble(_Symbol,SYMBOL_ASK)+tp,"buy");}
      else{
         for(int i=0; i<PositionsTotal(); i++){
            ulong ticet = PositionGetTicket(i);
            if(PositionSelectByTicket(ticet))
               if(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_SELL){trade.PositionClose(ticet); trade.Buy(LotSize,_Symbol,0,SymbolInfoDouble(_Symbol,SYMBOL_ASK)-sl,SymbolInfoDouble(_Symbol,SYMBOL_ASK)+tp,"buy");}
         }
      }
   }
   
   if(rsi_value<50-gap){
      if(PositionsTotal()==0){ trade.Sell(LotSize,_Symbol,0,SymbolInfoDouble(_Symbol,SYMBOL_BID)+sl,SymbolInfoDouble(_Symbol,SYMBOL_BID)-tp,"sell");}
      else{
         for(int i=0; i<PositionsTotal(); i++){
            ulong ticet = PositionGetTicket(i);
            if(PositionSelectByTicket(ticet))
               if(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY){trade.PositionClose(ticet); trade.Sell(LotSize,_Symbol,0,SymbolInfoDouble(_Symbol,SYMBOL_BID)+sl,SymbolInfoDouble(_Symbol,SYMBOL_BID)-tp,"sell");}
         }
      }
   }
      

}