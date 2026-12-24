//+------------------------------------------------------------------+
//|                                     Simple Hedging EA.mq5        |
//|                                     Copyright 2025, Gemini       |
//|                                     https://www.google.com/gemini|
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, Gemini"
#property link      "https://www.google.com/gemini"
#property version   "1.00"

#include <Trade/Trade.mqh>

//--- input parameters
input int atrPeriod =240;
input int sampeling = 5;
input double    sl_atr  = 4;
input double    tp_sl  = 5;
input double lot_min   = 1;
input bool BUY = true;
input bool SELL = false;
input int maxTrades = 0;
input double maxLoad = 99;
int ATR_h;
//--- global variables
CTrade trade;
struct Enteries{
   //datetime Time; 
   //string type; 
   double ask; 
   double bid; 
   //int spread; 
   //double slATR; 
   //double tCos; 
   //double tSin; 
   string comment;
} entery[];
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
  ATR_h = iATR(_Symbol,PERIOD_M1,atrPeriod);
   EventSetTimer(sampeling*60);
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   //--- stop the timer
  SaveData();
   //EventKillTimer();
  }

//+------------------------------------------------------------------+
//| Timer function                                                   |
//+------------------------------------------------------------------+
void OnTimer()
  {
   static datetime last_time = iTime(_Symbol,PERIOD_M1,0);
   if(last_time == iTime(_Symbol,PERIOD_M1,0)) return;
   last_time = iTime(_Symbol,PERIOD_M1,0);
   
   static double array[] , sl, tp;
   static string buy_ID, sel_ID;
   static double lot_size = SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN)*lot_min;
   
   CopyBuffer(ATR_h,0,1,1,array);
   sl = array[0]*sl_atr;
   tp = sl*tp_sl;
   
   buy_ID = (string)((int)iTime(_Symbol,PERIOD_M1,0))+"buy";
   sel_ID = (string)((int)iTime(_Symbol,PERIOD_M1,0))+"sell";

   //---
   //if(maxTrades>0){
   //   static int trades = 0;
   //   trades ++;
   //if(trades >maxTrades)return;
   //} 
   //---
   //if(maxLoad>0 && AccountInfoDouble(ACCOUNT_EQUITY)<AccountInfoDouble(ACCOUNT_BALANCE)*(1-maxLoad/100)) return;
   //---
//   MqlDateTime deal_time_struct;
//   TimeToStruct(iTime(_Symbol,PERIOD_M1,0), deal_time_struct);
//   
//   long seconds_in_day = deal_time_struct.hour * 3600 + deal_time_struct.min * 60 + deal_time_struct.sec;
//   double tSin = MathSin(2 * M_PI * seconds_in_day / 86400.0);
//   double tCos = MathCos(2 * M_PI * seconds_in_day / 86400.0);
   //---
   //if(BUY){
      trade.Buy(lot_size, _Symbol, SymbolInfoDouble(_Symbol, SYMBOL_ASK)
                        , SymbolInfoDouble(_Symbol, SYMBOL_BID) - sl
                        , SymbolInfoDouble(_Symbol, SYMBOL_ASK) + tp
                        ,buy_ID);
                        
      ArrayResize(entery,entery.Size()+1,0);
      //entery[entery.Size()-1].Time = iTime(_Symbol,PERIOD_M1,0);
      //entery[entery.Size()-1].type = "buy";
      entery[entery.Size()-1].ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      entery[entery.Size()-1].bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      //entery[entery.Size()-1].spread = (int)((SymbolInfoDouble(_Symbol, SYMBOL_ASK)-SymbolInfoDouble(_Symbol, SYMBOL_BID))/Point());
      //entery[entery.Size()-1].slATR = NormalizeDouble(array[0],7);
      //entery[entery.Size()-1].tSin = NormalizeDouble(tSin,7);
      //entery[entery.Size()-1].tCos = NormalizeDouble(tCos,7);
      entery[entery.Size()-1].comment = buy_ID;
   //}
//   if(SELL){
//      trade.Sell(lot_size, _Symbol, SymbolInfoDouble(_Symbol, SYMBOL_BID)
//                        , SymbolInfoDouble(_Symbol, SYMBOL_ASK) + sl
//                        , SymbolInfoDouble(_Symbol, SYMBOL_BID) - tp
//                        ,sel_ID);
//                        
//      ArrayResize(entery,entery.Size()+1,0);
      //entery[entery.Size()-1].Time = iTime(_Symbol,PERIOD_M1,0);
      //entery[entery.Size()-1].type = "sell";
      //entery[entery.Size()-1].ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      //entery[entery.Size()-1].bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      //entery[entery.Size()-1].spread = (int)((SymbolInfoDouble(_Symbol, SYMBOL_ASK)-SymbolInfoDouble(_Symbol, SYMBOL_BID))/Point());
      //entery[entery.Size()-1].slATR = NormalizeDouble(array[0],7);
      //entery[entery.Size()-1].tSin = NormalizeDouble(tSin,7);
      //entery[entery.Size()-1].tCos = NormalizeDouble(tCos,7);
   //   entery[entery.Size()-1].comment = sel_ID;
   //}
  SaveData();
  }

//+------------------------------------------------------------------+
//| SaveData                                                         |
//+------------------------------------------------------------------+
void SaveData()
  {
  if(TimeCurrent()<D'2025.01.01 00:00:00') return;
   static datetime last_month = iTime(_Symbol,PERIOD_MN1,0);
   datetime new_month = iTime(_Symbol,PERIOD_MN1,0);
   if(last_month == new_month)return;
   last_month = new_month;
   
   if(!HistorySelect(0, TimeCurrent()+10))return;
   
   struct DealsData{
      ulong entery;
      ulong id;
      datetime time;
      double profit;
      string comment;
   } deals_data[];
   
   for(int i = 0; i < HistoryDealsTotal(); i++)
   {
      ArrayResize(deals_data,i+1,0);
      
      ulong deal_ticket = HistoryDealGetTicket(i);
      deals_data[i].id = HistoryDealGetInteger(deal_ticket,DEAL_POSITION_ID);
      deals_data[i].time = (datetime)HistoryDealGetInteger(deal_ticket,DEAL_TIME);
      deals_data[i].profit = HistoryDealGetDouble(deal_ticket,DEAL_PROFIT) 
                              + HistoryDealGetDouble(deal_ticket,DEAL_COMMISSION) 
                              + HistoryDealGetDouble(deal_ticket,DEAL_SWAP) 
                              + HistoryDealGetDouble(deal_ticket,DEAL_FEE);
      deals_data[i].comment = HistoryDealGetString(deal_ticket,DEAL_COMMENT);
   }

   string fileName ="ANN\\enteries_"+(string)_Symbol+(string)sampeling+".csv";
   int fileHandle = FileOpen(fileName,FILE_WRITE|FILE_CSV|FILE_COMMON);

   FileWrite(fileHandle
            //,"Time"
            //,"type"
            ,"ask"
            ,"bid"
            //,"spread"
            //,"slATR"
            //,"tSin"
            //,"tCos"
            ,"comment"
            );
   for(int i=0; i<(int)entery.Size(); i++)
      FileWrite(fileHandle
               //,(string)entery[i].Time
               //,(string)entery[i].type
               ,(string)entery[i].ask
               ,(string)entery[i].bid
               //,(string)entery[i].spread
               //,(string)entery[i].slATR
               //,(string)entery[i].tSin
               //,(string)entery[i].tCos
               ,(string)entery[i].comment
               );
   FileClose(fileHandle);   


   fileName ="ANN\\deals_"+(string)_Symbol+(string)sampeling+".csv";
   fileHandle = FileOpen(fileName,FILE_WRITE|FILE_CSV|FILE_COMMON);

   FileWrite(fileHandle
            ,"Time"
            ,"Profit"
            ,"id"
            ,"comment"
            );
   for(int i=0; i<(int)deals_data.Size(); i++)
      FileWrite(fileHandle
               ,(string)deals_data[i].time
               ,(string)deals_data[i].profit
               ,(string)deals_data[i].id
               ,(string)deals_data[i].comment
               );
   FileClose(fileHandle);   






}
