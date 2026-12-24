//+------------------------------------------------------------------+
//|                                                       Common.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
//+------------------------------------------------------------------+
//| Functions & Enums                                                |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| SignalClass                                                      |
//+------------------------------------------------------------------+
enum SignalEnum{
   openBuy,
   closBuy,
   openSel,
   closSel,
   null,
   //---
   newSignal,
   accepted,
   rejected,
   expired,
};
//---
struct SignalStruct{
   datetime          time;          // signal time
   string            name;          // signal generator name
   int               magic;         // signal generator magic number
   string            symbol;
   ENUM_TIMEFRAMES   timeframe;
   int               barNumber;
   //---
   SignalEnum        signal;
   SignalEnum        status;
   string            indData[];
};
//+------------------------------------------------------------------+
//| MarketClass                                                      |
//+------------------------------------------------------------------+
enum MarketEnum{
   strongBuy,
   buy,
   hold,
   sell,
   strongSell,
};
//---
struct MarketStruct{
   datetime          time;          
   string            name;          
   int               magic;         
   string            symbol;
   ENUM_TIMEFRAMES   timeframe;
   int               barNumber;
   //---
   MarketEnum        curent;
   MarketEnum        future;
   string            indData[];
};
//+------------------------------------------------------------------+
//| PositionsClass                                                   |
//+------------------------------------------------------------------+
struct AccountStruct{
   datetime       time;
   double         balance;
   double         equity;
};
//---
struct DealsStruct{
   string         symbol;
   int            magic;
   string         comment;
   ENUM_DEAL_TYPE type;    // Buy-Sell
   datetime       openTime;
   
   double         profit;
   double         profitMax;
   double         profitMin;
      
   ulong          groupTicket;      // first deal ticket of series
   int            level;            // for grid , recovery ...
   
   SignalStruct   openSignal; // the signal that lead to open this pos
   MarketStruct   openMarket; // market regiment just befor opening this pos
   double         openPrice;
   ulong          openTicket;
   MqlTick        openTick;
   
   SignalStruct   closSignal; // the signal that lead to close this pos
   MarketStruct   closMarket; // market regiment just befor closing this pos
   datetime       closeTime;
   ulong          closeTicket;
   double         closPrice;
   MqlTick        closTick;
};
//+------------------------------------------------------------------+
//| ValidationClass                                                  |
//+------------------------------------------------------------------+
struct ValidationClass{
   datetime       time;
   SignalStruct   signal;
   AccountStruct  account;
   DealsStruct    openPos[];
   MqlRates       rate;
   MqlTick        tick;
};
//+------------------------------------------------------------------+
//| StrategyClass                                                    |
//+------------------------------------------------------------------+
