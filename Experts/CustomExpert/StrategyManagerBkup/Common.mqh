//+------------------------------------------------------------------+
//|                                                       Common.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
//+------------------------------------------------------------------+
//| defines                                                          |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| DLL imports                                                      |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| EX5 imports                                                      |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| StatuseEnum                                                      |
//+------------------------------------------------------------------+
enum StatusEnum{
   //--- signal
   noSignal,
   newSignal,
   oldSignal,
   accepted,
   rejected,
   //--- account
   normal,
   underBudget,
   //--- deals
   isOpen,
   closed,
   win,
   loss,
};
//+------------------------------------------------------------------+
//| SignalOutputStruct                                               |
//+------------------------------------------------------------------+
struct SignalStruct{
   string            symbol;
   double            points;         // symbol points
   double            digits;        // symbol digits
   int               magic;         // magic number
   string            name;          // signal generator name
   ENUM_TIMEFRAMES   timeframe;
   //---
   datetime          time;          // signal time
   int               bar;
   bool              openBuy;
   bool              closBuy;
   bool              openSel;
   bool              closSel;
   double            sl;
   double            tp;
   StatusEnum        status;
   string            indData[];
};
//+------------------------------------------------------------------+
//|   accountStruct                                                  |
//+------------------------------------------------------------------+
struct accountStruct{
   datetime    time;
   double      balance;
   double      equity;
   StatusEnum  status;
};
//+------------------------------------------------------------------+
//|   dealsStruct                                                    |
//+------------------------------------------------------------------+
struct dealsStruct{
   string      symbol;
   int         magicNumber;
   string      comment;
   ENUM_DEAL_TYPE type;    // Buy-Sell
   
   datetime    openTime;
   datetime    closeTime;
   ulong       openTicket;
   ulong       closeTicket;
   
   double      openPrice;
   double      closePrice;
   
   double      profit;
   double      profitMax;
   double      profitMin;
   
   string      signalName;
   string      indData[];
   
   ulong       groupTicket;            // first deal ticket of series
   int         level;           // for grid , recovery ...
   
   StatusEnum  status;
};
//+------------------------------------------------------------------+
//|   repotStruct                                                    |
//+------------------------------------------------------------------+
struct repotStruct{
   string   signalName;
   string   posManName;
   datetime time;
   
   double   balance;
   double   equity;
   double   profit;
   double   openprofit;
   
   datetime duration;
   double   initialDeposit;
   double   totalNetProfit;
   double   grossProfit;
   double   grossLoss;
   
   double   balanceDdnAbs;
   double   balanceDdnMax;
   double   balanceDdnRel;
   
   double   equityDdnAbs;
   double   equityDdnMax;
   double   equityDdnRel;
   
   double   profitFactor;
   double   recoveryFactor;
   
   double   expectedPayoff;
   double   sharpeRatio;
   double   zScore;
   
   int      totalTrades;
   int      shortTrades;
   int      longTrades;
   int      profitTrades;
   int      lossTrades;
   
   double   largetProfitTrade;
   datetime largetProfitDate;
   double   largetLossTrade;
   datetime largetLossDate;
   
   int      maxConWins;
   double   maxConProfit;
   double   avrConProfit;
   int      maxConLosses;
   double   maxConLoss;
   double   avrConLoss;
   
   StatusEnum     status;
};
//+------------------------------------------------------------------+
//|   PosManStruct                                                   |
//+------------------------------------------------------------------+
struct PosManagerStruct{
   string name;
   accountStruct  account[];
   SignalStruct   signals[];
   dealsStruct    deals[];
   repotStruct    repot[];
   StatusEnum     status;
   
};
//+------------------------------------------------------------------+
