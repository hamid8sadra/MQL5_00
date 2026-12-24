//+------------------------------------------------------------------+
//|                                                   RSI-v01.00.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
#include <MovingAverages.mqh>
#include  <Trade/Trade.mqh>
CTrade traid;
int rsiHandler1,rsiHandler2,atrHandler1;
double rsi1[],rsi2[],rsi3[],atr1[];
input ENUM_APPLIED_PRICE RSI1_PRICE = PRICE_CLOSE;
input ENUM_APPLIED_PRICE RSI2_PRICE = PRICE_CLOSE;
input ENUM_MA_METHOD MA_METHOD = MODE_SMA;
int base = 5;
double step = M_E;
double per1,per2,per3;
double lastBuy=-1,lastSel=-1;
int buyCount=0,selCount=0;
double lasRSI1=50,lastRSI2=50;
input double RSI1_Step = 0;
input double RSI2_Distance = 1;
input double ATR1_Step = 0;
input bool ADD = false;
input double ADD_Step = 0;
input double lot = 0.1;
int OnInit()
  {
//---
   per1 = (double)base*MathPow(step,RSI1_Step);
   per2 = (double)base*MathPow(step,RSI1_Step + RSI2_Distance);
   per3 = (double)base*MathPow(step,ATR1_Step);
   rsiHandler1 = iRSI(_Symbol,PERIOD_CURRENT,(int)per1,RSI1_PRICE);
   rsiHandler2 = iRSI(_Symbol,PERIOD_CURRENT,(int)per2,RSI2_PRICE);
   atrHandler1 = iATR(_Symbol,PERIOD_CURRENT,(int)per3);
   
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
   if(iBars(_Symbol,PERIOD_CURRENT)<=MathMax(per1,per2))
      return;
   CopyBuffer(rsiHandler1,0,0,1,rsi1);
   CopyBuffer(rsiHandler2,0,0,1,rsi2);
   CopyBuffer(atrHandler1,0,0,1,atr1);
   
   rsi1[0] = average(rsi1[0],lasRSI1,per1);
   rsi2[0] = average(rsi2[0],lasRSI1,per2);
   
   rsi1[0] = (int)rsi1[0];
   rsi2[0] = (int)rsi2[0];
   //---
   bool conds_0 = rsi1[0]>50;
   bool conds_1 = rsi1[0]<50;
   bool conds_2 = rsi2[0]>50;
   bool conds_3 = rsi2[0]<50;
   double gap = MathPow(step,ADD_Step);
   double ask = SymbolInfoDouble(_Symbol,SYMBOL_ASK) ;
   double prc = atr1[0]*MathPow(step,ADD_Step);
   bool conds_4 = SymbolInfoDouble(_Symbol,SYMBOL_ASK) >= lastBuy + atr1[0]*MathPow(step,ADD_Step);
   bool conds_5 = SymbolInfoDouble(_Symbol,SYMBOL_BID) <= lastSel - atr1[0]*MathPow(step,ADD_Step);
   //---
   contPos();
   if(conds_2 && conds_0)
      openBuy();
   if(conds_3 && conds_1)
      openSel();
   if(conds_2 && conds_0 && ADD)
      addBuy();
   if(conds_3 && conds_1 && ADD)
      addSel();
   if(!(conds_2 && conds_0))
      closBuy();
   if(!(conds_3 && conds_1))
      closSel();
  printf("");}
//+------------------------------------------------------------------+
void contPos(){
   buyCount = 0;
   selCount = 0;
   for(int i=0; i<PositionsTotal(); i++){
      ulong ticket = PositionGetTicket(i);
      if(PositionSelectByTicket(ticket)){
         if(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY)
            buyCount ++;
         if(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_SELL)
            selCount ++;
      }
   }
}
//+------------------------------------------------------------------+
void openBuy(){
   contPos();
   if(buyCount>0)
      return;
   if(traid.Buy(lot,_Symbol,0,0,0,"buy"+(string)buyCount)){
      lastBuy = SymbolInfoDouble(_Symbol,SYMBOL_ASK);
      buyCount ++;
   }
}
//+------------------------------------------------------------------+
void closBuy(){
   contPos();
   if(buyCount==0)
   return;
   for(int i=0; i<PositionsTotal(); i++){
      ulong ticket = PositionGetTicket(i);
      if(PositionSelectByTicket(ticket)){
         if(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY)
            traid.PositionClose(ticket);
      }
   }
   contPos();
   if(buyCount==0)
      lastBuy=-1;
}
//+------------------------------------------------------------------+
void addBuy(){
   if(lastBuy<0 || buyCount<=0 || !ADD)
      return;
   if(traid.Buy(lot,_Symbol,0,0,0,"buy"+(string)buyCount)){
      lastBuy = SymbolInfoDouble(_Symbol,SYMBOL_ASK);
      buyCount ++;
   }
}
//+------------------------------------------------------------------+
void openSel(){
   contPos();
   if(selCount>0)
      return;
   if(traid.Sell(lot,_Symbol,0,0,0,"sel"+(string)selCount)){
      lastSel = SymbolInfoDouble(_Symbol,SYMBOL_BID);
      selCount ++;
   }
}
//+------------------------------------------------------------------+
void closSel(){
   contPos();
   if(selCount==0)
   return;
   for(int i=0; i<PositionsTotal(); i++){
      ulong ticket = PositionGetTicket(i);
      if(PositionSelectByTicket(ticket)){
         if(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_SELL)
            traid.PositionClose(ticket);
      }
   }
   contPos();
   if(selCount==0)
      lastSel=-1;
}
//+------------------------------------------------------------------+
void addSel(){
   if(lastSel<0 || selCount<=0 || !ADD)
      return;
   if(traid.Sell(lot,_Symbol,0,0,0,"buy"+(string)selCount)){
      lastSel = SymbolInfoDouble(_Symbol,SYMBOL_BID);
      selCount ++;
   }
}
//+------------------------------------------------------------------+
double average(double newValue, double lastValue, double period){
   double avrg = lastValue+(newValue-lastValue)/period;
   lastValue = avrg;
return(avrg);
}