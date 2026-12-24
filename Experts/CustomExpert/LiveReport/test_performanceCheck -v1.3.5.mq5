//+------------------------------------------------------------------+
//|                                              Moving Averages.mq5 |
//|                   Copyright 2009-2013, MetaQuotes Software Corp. |
//|                                              http://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2009-2013, MetaQuotes Software Corp."
#property link      "http://www.mql5.com"
//#property version   "1.00"

#include <Trade\Trade.mqh>
#include <CSVIO-v1.0.0.mqh>
#include "performanceCheck - v1.3.5.mqh" // Updated include

CTrade trad;
PerformanceChecker* liveControlArray[]; // Renamed array
CSVIO* liveTest;
CSVIO* liveControlCsv;

//---
string Inp_InputFilePath = "liveControl_input.csv";
input datetime Inp_startFrom = D'2025.07.025 00:00:00';
input bool Inp_saveReportsToCSV = true;
input bool Inp_saveHistoryToCSV = true;
input uint NewReportEveryMinutes = 1;
input uint firstReportDelayHoures = 0;
input int OpenRandomTradesHoures = 0;
bool SingleSymbolTimeframe = true;

//---
struct SymbolTimeframeComment{ // Renamed struct
   string symbol;
   string timeframe;
   string comment;
};
SymbolTimeframeComment cmnts[]; // Renamed array
datetime controlStart = TimeCurrent() + firstReportDelayHoures*3600;
bool LiveControlInitialized = false; // Renamed boolean

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit(void)
  {
   EventSetTimer(NewReportEveryMinutes * 60);

   if(TimeCurrent() >= controlStart) {
      LiveControlInit(Inp_InputFilePath, Inp_startFrom, Inp_saveReportsToCSV, NewReportEveryMinutes, Inp_saveHistoryToCSV, SingleSymbolTimeframe);
      LiveControlInitialized = true;
   }

   if(OpenRandomTradesHoures > 0 && AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO) {
      liveTest = new CSVIO(Inp_InputFilePath, false, true, CSV_MODE_MEMORY);
      if(!liveTest.load()) {
          delete(liveTest);
          return(INIT_FAILED);
      }
      
      int rows = liveTest.getRowsCount();
      if(rows <= 0) {
         delete(liveTest);
         return(INIT_FAILED);
      }
      
      if(SingleSymbolTimeframe) {
         rows = 1;
      }
      
      ArrayResize(cmnts, rows, 0);
      for(int i = 0; i < rows; i++) {
         cmnts[i].symbol    = (string)liveTest.getCell(i, 0);
         cmnts[i].timeframe = (string)liveTest.getCell(i, 1);
         cmnts[i].comment   = "EA" + cmnts[i].symbol + "/" + (string)((int)cmnts[i].timeframe * 60) + "/test";
      }
      delete(liveTest);
   }
   
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Deinitialization function                                        |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(OpenRandomTradesHoures > 0 && AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO) {
      for(int i = 0; i < PositionsTotal(); i++) {
         ulong ticket = PositionGetTicket(i);
         trad.PositionClose(ticket);
      }
   }
   
   for(int i = 0; i < ArraySize(liveControlArray); i++) {
      liveControlArray[i].report(TimeCurrent());
   }
   
   for(long i = 0; i < liveControlArray.Size(); i++) {
      delete(liveControlArray[i]);
   }
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick(void)
  {
   static datetime lastEntryTime = 0;
   static int symbolTimeIndex = 0;
   
   if(OpenRandomTradesHoures > 0 && AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO) {
      if(TimeCurrent() - lastEntryTime >= OpenRandomTradesHoures * 3600 + MathRand() % (OpenRandomTradesHoures * 360)) {
         lastEntryTime = TimeCurrent();
         string symbol = cmnts[symbolTimeIndex].symbol;
         double lot = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
         double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
         
         // Randomize stop loss and take profit
         double slPoints = 100 + (MathRand() % 10);
         double tpPoints = 200 + (MathRand() % 10);
         double stopLoss = slPoints * point;
         double takeProfit = tpPoints * point;
         
         string comment = cmnts[symbolTimeIndex].comment;
         
         if(MathRand() % 2 == 0) { // Randomly decide to buy or sell
            trad.Buy(lot, symbol, 0, SymbolInfoDouble(symbol, SYMBOL_BID) - stopLoss, SymbolInfoDouble(symbol, SYMBOL_ASK) + takeProfit, comment);
         } else {
            trad.Sell(lot, symbol, 0, SymbolInfoDouble(symbol, SYMBOL_ASK) + stopLoss, SymbolInfoDouble(symbol, SYMBOL_BID) - takeProfit, comment);
         }
         
         symbolTimeIndex++;
         if(symbolTimeIndex >= (int)cmnts.Size()) {
            symbolTimeIndex = 0;
         }
      }
   }
  }