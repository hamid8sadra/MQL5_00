//+------------------------------------------------------------------+
//|                                                 RegressionEA.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#include <Trade/Trade.mqh>
CTrade trade;
//---
double eStp = MathPow(M_E,0.5);
enum futureBarsEnum{
f3=3 ,f5=5,f10=10 ,f15=15,f20=20 ,f30=30 ,f60=60 ,f120=120
};
input futureBarsEnum futureBars = f15;
input int pastBarsRatio =4;

//---
input int      degree=3;
 double   kstd=2.0;
 int      bars= (int)(((double)futureBars)*MathPow(eStp,pastBarsRatio));
 int      nextBars=futureBars;
enum modes{
   mod1,
   mod2,
   mod3,
};
input modes Mod = mod3;
//--- indicator buffers
double         hBuffer[];// data
double         hcBuffer[];// color
double         mBuffer[];// data
double         mcBuffer[];// color
double         lBuffer[];// data
double         lcBuffer[];// color
int regrHandle;
//---
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
//---
   //regrHandle = iCustom(_Symbol,PERIOD_CURRENT,"i-Regr-2.0.ex5",degree,kstd,bars);
   regrHandle = iCustom(_Symbol,PERIOD_CURRENT,"i-Regr-2.10.ex5",degree,kstd,bars,nextBars,false);
   //regrHandle = iCustom(_Symbol,PERIOD_CURRENT,"i-Regr-2.10.ex5",degree,kstd,bars,nextBars,true);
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
   static int lastBar =0;
   if(lastBar == iBars(_Symbol,PERIOD_CURRENT))
      return;
   lastBar = iBars(_Symbol,PERIOD_CURRENT);
   string symbol  = _Symbol;
   double digits  = (double)SymbolInfoInteger(symbol,SYMBOL_DIGITS);   
   double spread  = (double)SymbolInfoInteger(symbol,SYMBOL_SPREAD);   
   double stops   = (double)SymbolInfoInteger(symbol,SYMBOL_TRADE_STOPS_LEVEL);   
   double freeze  = (double)SymbolInfoInteger(symbol,SYMBOL_TRADE_FREEZE_LEVEL);  
   double bid     = SymbolInfoDouble(symbol,SYMBOL_BID); 
   double ask     = SymbolInfoDouble(symbol,SYMBOL_ASK); 
   double point   = SymbolInfoDouble(symbol,SYMBOL_POINT); 
   double tick    = SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE); 
   double cntrac  = SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE); 
   double vMin    = SymbolInfoDouble(symbol,SYMBOL_VOLUME_MIN); 
   double vMax    = SymbolInfoDouble(symbol,SYMBOL_VOLUME_MAX); 
   double vLimit  = SymbolInfoDouble(symbol,SYMBOL_VOLUME_LIMIT); 
   double margin  = SymbolInfoDouble(symbol,SYMBOL_MARGIN_INITIAL); 

   ////---
   CopyBuffer(regrHandle,0,0,bars + nextBars,hBuffer);
   CopyBuffer(regrHandle,1,0,bars + nextBars,hcBuffer);
   CopyBuffer(regrHandle,2,0,bars + nextBars,mBuffer);
   CopyBuffer(regrHandle,3,0,bars + nextBars,mcBuffer);
   CopyBuffer(regrHandle,4,0,bars + nextBars,lBuffer);
   CopyBuffer(regrHandle,5,0,bars + nextBars,lcBuffer);
   //---
   ArraySetAsSeries(hBuffer,true);
   ArraySetAsSeries(hcBuffer,true);
   ArraySetAsSeries(mBuffer,true);
   ArraySetAsSeries(mcBuffer,true);
   ArraySetAsSeries(lBuffer,true);
   ArraySetAsSeries(lcBuffer,true);
   
   //---
   int futr = 0;
   int crnt = nextBars -1;
   int past = bars + nextBars -1;
   //---
   bool futrSideUp = hcBuffer[futr] == 0;
   bool futrSideDn = hcBuffer[futr] == 1;
   bool futrMidlUp = mcBuffer[futr] == 0;
   bool futrMidlDn = mcBuffer[futr] == 1;
   
   bool crntSideUp = hcBuffer[crnt] == 0;
   bool crntSideDn = hcBuffer[crnt] == 1;
   bool crntMidlUp = mcBuffer[crnt] == 0;
   bool crntMidlDn = mcBuffer[crnt] == 1;
   
   bool priceBrekUp = bid >= hBuffer[crnt];
   bool priceUpLine = bid <= hBuffer[crnt] && ask >= hBuffer[crnt];
   bool priceInUper = bid >= mBuffer[crnt] && ask <= hBuffer[crnt];
   bool priceMdLine = bid <= mBuffer[crnt] && ask >= mBuffer[crnt];
   bool priceInLowr = bid >= lBuffer[crnt] && ask <= mBuffer[crnt];
   bool priceDnLine = bid <= lBuffer[crnt] && ask >= lBuffer[crnt];
   bool priceBrekDn = ask <= lBuffer[crnt];
   
   double priceDiv = hBuffer[crnt] - lBuffer[crnt];
   //---
   bool buyOpen = false;
   bool buyClos = false;
   bool selOpen = false;
   bool selClos = false;
   switch (Mod){
      case mod1:
         buyOpen = priceBrekUp;
         buyClos = priceInLowr;
         selOpen = priceBrekDn;
         selClos = priceInUper;
         break;
      case mod2:
         buyOpen = priceBrekDn;
         buyClos = priceBrekUp;
         selOpen = priceBrekUp;
         selClos = priceBrekDn;
         break;
      case mod3:
         buyOpen = priceBrekDn && crntSideUp;
         buyClos = priceBrekUp || futrSideDn;
         selOpen = priceBrekUp && crntSideDn;
         selClos = priceBrekDn || futrSideUp;
         break;
         
   }
   //---
   int buyPositions = 0;
   int selPositions = 0;
   for(int i=0; i<PositionsTotal(); i++){
      ulong ticket = PositionGetTicket(i);
      if(PositionSelectByTicket(ticket)){
         if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY)
            buyPositions ++;
         if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL)
            selPositions ++;
      }
   }
   //---
   if(buyOpen && buyPositions == 0)
      trade.Buy(0.1,_Symbol,0,0,0,NULL);
   if(selOpen && selPositions == 0)
      trade.Sell(0.1,_Symbol,0,0,0,NULL);
   //---
   for(int i=0; i<PositionsTotal(); i++){
      ulong ticket = PositionGetTicket(i);
      if(PositionSelectByTicket(ticket)){
         if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY && buyClos)
            trade.PositionClose(ticket);
         if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL && selClos)
            trade.PositionClose(ticket);
      }
   }
   //---


  }
//+------------------------------------------------------------------+
