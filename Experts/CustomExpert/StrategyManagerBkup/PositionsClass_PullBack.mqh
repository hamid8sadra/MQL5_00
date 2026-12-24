//+------------------------------------------------------------------+
//|                                      positionsClass_pullback.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#include "Common.mqh"
//---
class PositionsClass_PullBack{
   private:
   public:
      accountStruct  account[];
      SignalStruct   signals[];
      dealsStruct    deals[];
      repotStruct    repot[];
      //---
      double   initialDeposit;
      double   riskPerDeal;
      double   riskPoints;
      double   lotSize;
      //---
      string   symbol;
      double   points;         // symbol points
      double   digits;        // symbol digits
      int      magic;         // magic number
      string   name;          // signal generator name
      ENUM_TIMEFRAMES
               timeframe;
      //---
      datetime time;
      double   balance;
      double   equity;
      //---
      StatusEnum
               status;

      //---
      void  PositionsClass_PullBack();
      void  ~PositionsClass_PullBack();
      bool  init(
                  string         inp_name
                  ,double        inp_initialDeposit
                  ,double        inp_riskPerDeal
                  ,SignalStruct  &firstSignal
                  ,bool          showComment
                  );
      bool        receive(SignalStruct &inp_signal);
      bool        recordEquity(ENUM_TIMEFRAMES   inp_timeframe);
      StatusEnum  checkStatus();
      bool        evaluateSignals();
      void        comment();
};
//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
PositionsClass_PullBack::PositionsClass_PullBack(void)
{
}
//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
PositionsClass_PullBack::~PositionsClass_PullBack(void)
{
}
//+------------------------------------------------------------------+
//| init                                                             |
//+------------------------------------------------------------------+
bool PositionsClass_PullBack::init(
                                 string         inp_name
                                 ,double        inp_initialDeposit
                                 ,double        inp_riskPerDeal
                                 ,SignalStruct  &firstSignal
                                 ,bool          showComment
                                 )
{
   name           = inp_name;
   initialDeposit = inp_initialDeposit;
   riskPerDeal    = inp_riskPerDeal;
   symbol         = firstSignal.symbol;
   points         = firstSignal.points;
   digits         = firstSignal.digits;
   magic          = firstSignal.magic;
   timeframe      = firstSignal.timeframe;
   status         = normal;
   //---
   if(AccountInfoDouble(ACCOUNT_EQUITY) < inp_initialDeposit)
      status = underBudget;
   //---
   ArrayResize(signals,1,0);
   signals[0] = firstSignal;
   ArrayResize(account,1,0);
   account[0].time      = iTime(symbol,timeframe,0);
   account[0].balance   = initialDeposit;
   account[0].equity    = initialDeposit;
   account[0].status    = status;
return(true);};
//+------------------------------------------------------------------+
//| receive                                                          |
//+------------------------------------------------------------------+
bool PositionsClass_PullBack::receive(SignalStruct &inp_signal)
{
   int size = ArraySize(signals);
   ArrayResize(signals,size+1,0);
   signals[size] = inp_signal;
return(true);};
//+------------------------------------------------------------------+
//| recordEquity                                                     |
//+------------------------------------------------------------------+
bool PositionsClass_PullBack::recordEquity(ENUM_TIMEFRAMES   inp_timeframe)
{
   int size = ArraySize(account);
   //---
   if(size<1)
      return(false);
   if(account[size-1].time == iTime(symbol,inp_timeframe,0))
      return(false);
   //---
   status   = checkStatus();
   //---
   ArrayResize(account,size+1,0);
   account[size].time      = iTime(symbol,inp_timeframe,0);
   account[size].balance   = balance;
   account[size].equity    = equity;
   account[size].status    = status;
return(true);};
//+------------------------------------------------------------------+
//| checkStatus                                                      |
//+------------------------------------------------------------------+
StatusEnum PositionsClass_PullBack::checkStatus(void)
{
   double profit = 0;
   for(int i=0; i<ArraySize(deals); i++)
      if(deals[i].status == closed)
         profit += deals[i].profit;
   double openProfit = 0;
   //---
   for(int i=0; i<ArraySize(deals); i++)
      if(deals[i].status == isOpen)
         openProfit += deals[i].profit;
   //---
   balance  = account[0].balance + profit;
   equity   = balance + openProfit;

return(normal);};
//+------------------------------------------------------------------+
//| comment                                                          |
//+------------------------------------------------------------------+
void PositionsClass_PullBack::comment(void)
{
};

