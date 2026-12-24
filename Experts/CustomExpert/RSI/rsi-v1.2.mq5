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
CTrade trade;
string rsi_path ="CustomIndicators\\TickRSI\\TickRSI-v1.0.3.ex5";
//--- Input parameters gbp - eur

input int      InpRSIPeriod   = 10;
input int      InpTEMAPeriod  = 8;
input int      InpATRPeriod   = 140; 
input double TP = 2;
input double SL = 0.1;
input double gap = 0.5;
input double LotSize = 0.1;
input bool useSpred = false; // to number
input bool useAdd = true; // to number atr
input bool useTrailing = true; // to number atr
input bool earlyStop = true; // to number
string last_trade = "";
double last_sl =0;
int rsihandle=0, atrhandle=0;
double rsi_array[],atr_array[];
//--- Global variables
double max_balance =0;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
   rsihandle = iCustom(_Symbol,PERIOD_CURRENT,rsi_path,InpRSIPeriod,InpATRPeriod,true);
   atrhandle = iATR(_Symbol, PERIOD_CURRENT, InpATRPeriod);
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
   //static datetime time =TimeCurrent();
   //if(time == iTime(_Symbol,PERIOD_CURRENT,0))
   //   return;
   //time == iTime(_Symbol,PERIOD_CURRENT,0);
   //---
   if(earlyStop){
       max_balance = MathMax(max_balance , AccountInfoDouble(ACCOUNT_BALANCE));
       if(AccountInfoDouble(ACCOUNT_BALANCE) < max_balance * 0.7)
            ExpertRemove();
   }
   //---
   if(useSpred){
      MqlTick tick;
      SymbolInfoTick(_Symbol,tick);
      static double spread = tick.ask - tick.bid;
      static double smin = spread;
      spread = tick.ask - tick.bid;
      smin = MathMin(smin,spread);
      if(spread > smin * 1.5)
         return;
   }
   //--- Get the current RSI value
   CopyBuffer(rsihandle,0,0,1,rsi_array);
   CopyBuffer(atrhandle,0,0,1,atr_array);
   double rsi_value = rsi_array[0];
   double atr_value = atr_array[0];
   
   double tp = TP*atr_value;
   double sl = SL*atr_value;
   
   if(rsi_value>50+gap){
      if(PositionsTotal()==0){ 
        trade.Buy(LotSize,_Symbol,0,SymbolInfoDouble(_Symbol,SYMBOL_ASK)-sl,SymbolInfoDouble(_Symbol,SYMBOL_ASK)+tp,"buy"); 
        last_trade="buy";
        last_sl = SymbolInfoDouble(_Symbol,SYMBOL_ASK)-sl;
      }
      else{
         for(int i=0; i<PositionsTotal(); i++){
            ulong ticet = PositionGetTicket(i);
            if(PositionSelectByTicket(ticet))
               if(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_SELL){
                   trade.PositionClose(ticet); 
                   trade.Buy(LotSize,_Symbol,0,SymbolInfoDouble(_Symbol,SYMBOL_ASK)-sl,SymbolInfoDouble(_Symbol,SYMBOL_ASK)+tp,"buy"); 
                   last_trade="buy";
                   last_sl = SymbolInfoDouble(_Symbol,SYMBOL_ASK)-sl;
               }
         }
      }
   }
   
    if(rsi_value<50-gap){
      if(PositionsTotal()==0){ 
            trade.Sell(LotSize,_Symbol,0,SymbolInfoDouble(_Symbol,SYMBOL_BID)+sl,SymbolInfoDouble(_Symbol,SYMBOL_BID)-tp,"sell"); 
            last_trade="sell";
            last_sl = SymbolInfoDouble(_Symbol,SYMBOL_BID)+sl;
            }
      else{
         for(int i=0; i<PositionsTotal(); i++){
            ulong ticet = PositionGetTicket(i);
            if(PositionSelectByTicket(ticet))
               if(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY){
                    trade.PositionClose(ticet); 
                    trade.Sell(LotSize,_Symbol,0,SymbolInfoDouble(_Symbol,SYMBOL_BID)+sl,SymbolInfoDouble(_Symbol,SYMBOL_BID)-tp,"sell"); 
                    last_trade="sell";
                    last_sl = SymbolInfoDouble(_Symbol,SYMBOL_BID)+sl;
                    }
         }
      }
   }
    if(PositionsTotal()==0){last_trade = "";}
    
    if(useAdd && PositionsTotal()!=0){
    
        if(last_trade == "buy" && SymbolInfoDouble(_Symbol,SYMBOL_ASK) >= last_sl + sl)
            trade.Buy(LotSize,_Symbol,0,SymbolInfoDouble(_Symbol,SYMBOL_ASK)-sl,SymbolInfoDouble(_Symbol,SYMBOL_ASK)+tp,"buy");
            
        if(last_trade == "sell" && SymbolInfoDouble(_Symbol,SYMBOL_BID) <= last_sl - sl)
            trade.Sell(LotSize,_Symbol,0,SymbolInfoDouble(_Symbol,SYMBOL_BID)+sl,SymbolInfoDouble(_Symbol,SYMBOL_BID)-tp,"sell");
    }
    
    if(useTrailing && PositionsTotal()!=0){
         for(int i=0; i<PositionsTotal(); i++){
            ulong ticet = PositionGetTicket(i);
            if(PositionSelectByTicket(ticet)){
               if(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY){
                    if(SymbolInfoDouble(_Symbol,SYMBOL_ASK) >= PositionGetDouble(POSITION_SL) + 0.1 * sl)
                        trade.PositionModify(ticet,SymbolInfoDouble(_Symbol,SYMBOL_ASK),PositionGetDouble(POSITION_TP));
               }
               if(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_SELL){
                    if(SymbolInfoDouble(_Symbol,SYMBOL_BID) <= PositionGetDouble(POSITION_SL) - 0.1 * sl)
                        trade.PositionModify(ticet,SymbolInfoDouble(_Symbol,SYMBOL_BID),PositionGetDouble(POSITION_TP));
               }
            }
         }
    }
}