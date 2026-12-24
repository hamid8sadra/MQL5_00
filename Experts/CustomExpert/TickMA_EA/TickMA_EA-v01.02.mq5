//+------------------------------------------------------------------+
//|                                             TickMA_EA-v01.00.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#include  <Trade/Trade.mqh>
CTrade traid;

enum mode {quaintile=0,percentile=1,mean=2,median=3};
string TickMA = "CustomIndicators/TickMA/TickMA-v01.05.ex5";
//string TickMA = "TickMA-v01.05.ex5";
int handle1 ,handle2 ;

//--- input parameters
input double lot = 0.1;
input bool Buy = true;
input bool Sell = true;
input bool ADD = true;
input int ADDlevel = 0;
double eStep = MathPow(M_E,0.5);

//---
input mode inp_Mod1 = quaintile;
input int inp_level1 = 80;
input int inp_PeriodTune1=5;
 
//input mode inp_Mod2 = quaintile;
//input int inp_level2 = 80;
//input int inp_diff=2;
 
 int shift = 0;
//---

double tickMA_up_1[] ,tickMA_up_2[] ,tickMA_dn_1[] ,tickMA_dn_2[] ;
double nextBuy=-1,nextSel=-1;
int buyCount=0,selCount=0;
double gap1, gap2;
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
//---
   handle1= iCustom(_Symbol,PERIOD_CURRENT,TickMA  ,inp_Mod1  ,inp_level1   ,inp_PeriodTune1 ,shift,clrBlue);
   //handle2= iCustom(_Symbol,PERIOD_CURRENT,TickMA  ,inp_Mod2  ,inp_level2   ,inp_PeriodTune1+inp_diff ,shift,clrRed);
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
//MqlDateTime now;
//TimeToStruct(TimeGMT(),now);
//if(now.hour<14 || now.hour>19){closSel();closBuy();return;}

   CopyBuffer(handle1,0,0,1,tickMA_up_1);
   CopyBuffer(handle1,1,0,1,tickMA_dn_1);
   //CopyBuffer(handle2,0,0,1,tickMA_up_2);
   //CopyBuffer(handle2,1,0,1,tickMA_dn_2);
   
   gap1 = (tickMA_up_1[0] - tickMA_dn_1[0])* MathPow(eStep,(double)ADDlevel);
   
   //gap2 = tickMA_up_2[0] - tickMA_dn_2[0];
   //---
   bool conds_0 = SymbolInfoDouble(_Symbol,SYMBOL_BID) >tickMA_up_1[0]; // enter buy
   bool conds_1 = SymbolInfoDouble(_Symbol,SYMBOL_ASK) <tickMA_dn_1[0]; // enter sell
   
   
   bool conds_2 = SymbolInfoDouble(_Symbol,SYMBOL_ASK) >= nextBuy && nextBuy>0; // add buy
   bool conds_3 = SymbolInfoDouble(_Symbol,SYMBOL_BID) <= nextSel && nextSel>0; // add sell
   
   
   if(!conds_0)
      closBuy();
   if(!conds_1)
      closSel();
      
   contPos();
   
   if(Buy && nextBuy<0) // no open buy
      if(conds_0)
         openBuy();
   if(Sell && nextSel<0) // no open sell
      if(conds_1)
         openSel();
         
   if(Buy && ADD)
      if(conds_2)
         openBuy();
   if(Sell && ADD)
      if(conds_3)
         openSel();
   //---
   
  }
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
   if(traid.Buy(lot,_Symbol,0,0,0,"buy"+(string)buyCount)){
      nextBuy = SymbolInfoDouble(_Symbol,SYMBOL_ASK) + gap1;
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
      nextBuy=-1;
}
//+------------------------------------------------------------------+
void openSel(){
   contPos();
   if(traid.Sell(lot,_Symbol,0,0,0,"sel"+(string)selCount)){
      nextSel = SymbolInfoDouble(_Symbol,SYMBOL_BID) - gap1;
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
      nextSel=-1;
}
//+------------------------------------------------------------------+













