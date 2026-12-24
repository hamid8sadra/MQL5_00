//+------------------------------------------------------------------+
//|                                                         temp.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
/*

classEA classEA_MA maExpert_EURUSD_15M;

onInit(){
 maExpert1.init(1000$ deposite, 2%risk, EURUSD, PERIOD_15M, mod[0])
}
onTimer(1D){
   maExpert_EURUSD_15M.estimate(past1M,1000$ deposite, 2%risk, EURUSD, PERIOD_15M, int outPutBestMode, double output bestMode Score);
   maExpert_EURUSD_15M.finish();
   for(maExpert_EURUSD_15M ... maExpert_GBPUSD_15M) >> top 5 best score >> {
      maExpert_EURUSD_15M.init(1000$ deposite, 2%risk, EURUSD, PERIOD_15M, mod[outPutBestMode]);
   }
}
onTimer(1M){
   for(all experts){
      expert.report();
      if(report is bad) >> expert.dontOpenNewPos / closeAll / whitdraw
      if(expert is good) >> deposit
   }
}
classEA_MA{
   report(dd, conLoss ...)
   finish(close all pos asap, remove indicators)
   estimate(price[m1Candles from past month or week], signals[on each candles] , enter/exits, balans/equity[])
   score(input array[balance/trades/equity] from estimate, input criteria, output score )
   mods[array for parameters from past optimizations]
   
   
   signal(bool enter/exit buy/sell, sl/tp, expireTime) >> input candle M1 >> output opinion : enter_buy = 4.5/5 
   risk( inputSignal, output Y/N, output lotsize)(traling sl, martingle, zeroOut)
#   signal_enterExit_MA/RSI...(m1Shift>>opinion)
    signal_Trend/side
    signal_volitilty
#   slTp_ATR/SAR..(m1shift>>opinion)
#   lot_fix/rel...(sltp,budget,margin,risk,symbol,openPositions...>>lotsize)
#   manager_fix/tralingATR/tralingSAR/freez/close...(risk, bigTrend, dd, openPositions, volatility...>>opinion: hold/close/add/redius/martingle/moveSLTP)
}
signals{
   Market ? trendStart trndEnd trend side flat 
   where is price? overBought overSold buyZone sellZone holdBuy holdSell AddBuy addSell rediusBuy rediusSell exitAll
   patterns: flag squize hammer ... 
   what is risk/profit? sl tp lotsize 
   manager: what to do with winner? with looser? change sltp / change lotsize add, close, freez 
   
   
   
}
*/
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
   
  }
//+------------------------------------------------------------------+
//| Timer function                                                   |
//+------------------------------------------------------------------+
void OnTimer()
  {
//---
   
  }
//+------------------------------------------------------------------+
//| Trade function                                                   |
//+------------------------------------------------------------------+
void OnTrade()
  {
//---
   
  }
//+------------------------------------------------------------------+
//| TradeTransaction function                                        |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction& trans,
                        const MqlTradeRequest& request,
                        const MqlTradeResult& result)
  {
//---
   
  }
//+------------------------------------------------------------------+
//| Tester function                                                  |
//+------------------------------------------------------------------+
double OnTester()
  {
//---
   double ret=0.0;
//---

//---
   return(ret);
  }
//+------------------------------------------------------------------+
//| TesterInit function                                              |
//+------------------------------------------------------------------+
void OnTesterInit()
  {
//---
   
  }
//+------------------------------------------------------------------+
//| TesterPass function                                              |
//+------------------------------------------------------------------+
void OnTesterPass()
  {
//---
   
  }
//+------------------------------------------------------------------+
//| TesterDeinit function                                            |
//+------------------------------------------------------------------+
void OnTesterDeinit()
  {
//---
   
  }
//+------------------------------------------------------------------+
//| ChartEvent function                                              |
//+------------------------------------------------------------------+
void OnChartEvent(const int32_t id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
  {
//---
   
  }
//+------------------------------------------------------------------+
//| BookEvent function                                               |
//+------------------------------------------------------------------+
void OnBookEvent(const string &symbol)
  {
//---
   
  }
//+------------------------------------------------------------------+
