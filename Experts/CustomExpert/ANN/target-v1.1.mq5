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
input int atrPeriod =24*60;
input int sampeling = 15;
input double    sl_atr  = 10;
input double    tp_sl  = 3;
input double lot_min   = 5;
input bool BUY = true;
input bool SELL = false;
input int maxTrades = 0;
input double maxLoad = 0;
input bool trailing = true;
input bool writeCSV = true;
int ATR_h;
//--- global variables
CTrade trade;
struct Enteries{
   datetime Time; 
   string type; 
   double ask; 
   double bid; 
   int spread; 
   double slATR; 
   double tCos; 
   double tSin; 
   string comment;
} entery;

struct DealsData{
   datetime time;
   double profit;
   ulong id;
   string comment;
} deals_data;

int fileHandle;
string dataAppend = "";
string fileName1 ="ANN\\enteries_"+(string)_Symbol+(string)sampeling+".csv";
string fileName2 ="ANN\\deals_"+(string)_Symbol+(string)sampeling+".csv";
bool start = false;
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
  ATR_h = iATR(_Symbol,PERIOD_M1,atrPeriod);
   EventSetTimer(sampeling*60);
   //---
   fileHandle = FileOpen(fileName1, FILE_WRITE |FILE_COMMON| FILE_BIN | ',');
   FileWrite(fileHandle, "Time,type,ask,bid,spread,slATR,tSin,tCos,comment");
   FileFlush(fileHandle);   
   FileClose(fileHandle);
   
   fileHandle = FileOpen(fileName2, FILE_WRITE |FILE_COMMON| FILE_BIN | ',');
   FileWrite(fileHandle, "Time,Profit,id,comment");
   FileFlush(fileHandle);   
   FileClose(fileHandle);
   
   
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   //--- stop the timer
   EventKillTimer();
  }
void OnTick() 
  { 
//   static datetime last_time = iTime(_Symbol,PERIOD_M1,0);
//   if(last_time == iTime(_Symbol,PERIOD_M1,0)) return;
//   last_time = iTime(_Symbol,PERIOD_M1,0);
//
//   static double array[];
//   CopyBuffer(ATR_h,0,1,1,array);
//   static int counter=0;
//   if(!start){
//      counter++;
//      if(counter>=atrPeriod) start=true;
//      else return;
//   }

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

   //static int counter=0;
   //if(!start){
   //   counter++;
   //   if(counter>=atrPeriod) start=true;
   //   else return;
   //}
   //Comment("=========== ATR: ",array[0]);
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
   if(maxLoad>0 && AccountInfoDouble(ACCOUNT_EQUITY)<AccountInfoDouble(ACCOUNT_BALANCE)*(1-maxLoad/100)) return;
   //---
   MqlDateTime deal_time_struct;
   TimeToStruct(iTime(_Symbol,PERIOD_M1,0), deal_time_struct);
   
   long seconds_in_day = deal_time_struct.hour * 3600 + deal_time_struct.min * 60 + deal_time_struct.sec;
   double tSin = MathSin(2 * M_PI * seconds_in_day / 86400.0);
   double tCos = MathCos(2 * M_PI * seconds_in_day / 86400.0);
   //---
   if(BUY){
      trade.Buy(lot_size, _Symbol, SymbolInfoDouble(_Symbol, SYMBOL_ASK)
                        , SymbolInfoDouble(_Symbol, SYMBOL_BID) - sl
                        , SymbolInfoDouble(_Symbol, SYMBOL_ASK) + tp
                        ,buy_ID);
      if(writeCSV){
         entery.Time = iTime(_Symbol,PERIOD_M1,0);
         entery.type = "buy";
         entery.ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
         entery.bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
         entery.spread = (int)((SymbolInfoDouble(_Symbol, SYMBOL_ASK)-SymbolInfoDouble(_Symbol, SYMBOL_BID))/Point());
         entery.slATR = NormalizeDouble(array[0],7);
         entery.tSin = NormalizeDouble(tSin,7);
         entery.tCos = NormalizeDouble(tCos,7);
         entery.comment = buy_ID;
         
         dataAppend = StringFormat( "%s,%s,%s,%s,%s,%s,%s,%s,%s",
                                    TimeToString(entery.Time, TIME_DATE|TIME_SECONDS),
                                    entery.type , 
                                    DoubleToString(entery.ask, 5), 
                                    DoubleToString(entery.bid, 5), 
                                    IntegerToString(entery.spread),
                                    DoubleToString(entery.slATR, 7), 
                                    DoubleToString(entery.tSin, 3), 
                                    DoubleToString(entery.tCos, 3), 
                                    entery.comment
                                    );
         AppendToCSV(fileName1, dataAppend);
      }                  
   }
   if(SELL){
      trade.Sell(lot_size, _Symbol, SymbolInfoDouble(_Symbol, SYMBOL_BID)
                        , SymbolInfoDouble(_Symbol, SYMBOL_ASK) + sl
                        , SymbolInfoDouble(_Symbol, SYMBOL_BID) - tp
                        ,sel_ID);
      if(writeCSV){
         entery.Time = iTime(_Symbol,PERIOD_M1,0);
         entery.type = "sell";
         entery.ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
         entery.bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
         entery.spread = (int)((SymbolInfoDouble(_Symbol, SYMBOL_ASK)-SymbolInfoDouble(_Symbol, SYMBOL_BID))/Point());
         entery.slATR = NormalizeDouble(array[0],7);
         entery.tSin = NormalizeDouble(tSin,7);
         entery.tCos = NormalizeDouble(tCos,7);
         entery.comment = sel_ID;
         
         dataAppend = StringFormat( "%s,%s,%s,%s,%s,%s,%s,%s,%s",
                                    TimeToString(entery.Time, TIME_DATE|TIME_SECONDS),
                                    entery.type , 
                                    DoubleToString(entery.ask, 5), 
                                    DoubleToString(entery.bid, 5), 
                                    IntegerToString(entery.spread),
                                    DoubleToString(entery.slATR, 7), 
                                    DoubleToString(entery.tSin, 3), 
                                    DoubleToString(entery.tCos, 3), 
                                    entery.comment
                                    );
         AppendToCSV(fileName1, dataAppend);
      }
   }
   
   if(trailing) TrailingStop(sl);
}

//+------------------------------------------------------------------+
//| TradeTransaction function                                        |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest &request,
                        const MqlTradeResult &result)
  {
//---
   if(writeCSV){
      if(trans.type == TRADE_TRANSACTION_DEAL_ADD){
         ulong deal_ticket = trans.deal;
         HistoryDealSelect(deal_ticket);
         deals_data.time = (datetime)HistoryDealGetInteger(deal_ticket,DEAL_TIME);
         deals_data.profit = HistoryDealGetDouble(deal_ticket,DEAL_PROFIT) 
                                 + HistoryDealGetDouble(deal_ticket,DEAL_COMMISSION) 
                                 + HistoryDealGetDouble(deal_ticket,DEAL_SWAP) 
                                 + HistoryDealGetDouble(deal_ticket,DEAL_FEE);
         deals_data.id = HistoryDealGetInteger(deal_ticket,DEAL_POSITION_ID);
         deals_data.comment = HistoryDealGetString(deal_ticket,DEAL_COMMENT);
         
         dataAppend = StringFormat( "%s,%s,%s,%s",
                                    TimeToString(deals_data.time, TIME_DATE|TIME_SECONDS),
                                    DoubleToString(deals_data.profit, 3), 
                                    IntegerToString(deals_data.id),
                                    deals_data.comment
                                    );
         AppendToCSV(fileName2, dataAppend);
      }
   }
//---
}


//+------------------------------------------------------------------+
void AppendToCSV(const string inp_filename, const string inp_dataToAppend)
{
    //int m_fileHandle = FileOpen(inp_filename, FILE_READ | FILE_WRITE | FILE_BIN |FILE_COMMON |FILE_SHARE_READ|FILE_SHARE_WRITE,',');
    int m_fileHandle = FileOpen(inp_filename, FILE_READ | FILE_WRITE | FILE_BIN |FILE_COMMON |FILE_SHARE_READ|FILE_SHARE_WRITE,',');
    printf(inp_dataToAppend);
    FileSeek(m_fileHandle, 0, SEEK_END); // Move to the end of the file
    FileWriteString(m_fileHandle, inp_dataToAppend + "\n"); // Append data and a new line character
    FileFlush(m_fileHandle); // Ensure data is written to disk
    FileClose(m_fileHandle); // Close the file

}

//+------------------------------------------------------------------+
//| Trailing Stop Function |
//+------------------------------------------------------------------+
void TrailingStop(const double sl_distance)
{
  for (int i = PositionsTotal() - 1; i >= 0; i--)
  {
    ulong position_ticket = PositionGetTicket(i);
    if (PositionSelectByTicket(position_ticket))
    {
      double current_sl = PositionGetDouble(POSITION_SL);
      double open_price = PositionGetDouble(POSITION_PRICE_OPEN);
      double current_price = SymbolInfoDouble(PositionGetString(POSITION_SYMBOL),
                                               (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? SYMBOL_BID : SYMBOL_ASK);
      double new_sl = 0;

      if (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) // Long position
      {
        new_sl = current_price - sl_distance;
        if (new_sl > current_sl && current_price > open_price + sl_distance)
        {
          trade.PositionModify(position_ticket, new_sl, PositionGetDouble(POSITION_TP));
        }
      }
      else if (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL) // Short position
      {
        new_sl = current_price + sl_distance;
        if (new_sl < current_sl && current_price < open_price - sl_distance)
        {
          trade.PositionModify(position_ticket, new_sl, PositionGetDouble(POSITION_TP));
        }
      }
    }
  }
}