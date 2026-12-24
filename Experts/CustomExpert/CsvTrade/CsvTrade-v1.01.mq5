//+------------------------------------------------------------------+
//|                                                IcebergOrders.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
/*
IcebergOrders - one

inputs from operator:
   inputFilePath = "input.csv";
   outputFilePath = "iceberg.csv";

on start:
struct[size of rows in input file]:
{
   order,symbol,time,type,size => fill from input files
   status,retcode,openPrice,ask,bid,,sl,tp,  => leave empty
}

Run:
   loop time : 
      not reached yet => nothing
      reached  => try to open opsition in current market price and sl/tp from file:
         if succed: status = opened
         if failed: status = failed => retry (maxDelaySeconds)
      older and not opened or failed => status = expired
   save results to csv file
*/
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.05"
#include <Trade\Trade.mqh>
#include <CSVIO-v1.0.0.mqh>
CTrade trade;
CSVIO* csv;
enum OrderStatus{null,opened,closed,expired,failed,setSLTP,};

struct OrderInfo{
   //int      order;
   //string   symbol;
   datetime time;
   string   type;
   double   size;
   //---
   OrderStatus status;
   double   sl;
   double   tp;
   int      retcode;
   datetime openTime;
   datetime local;
   datetime server;
   datetime gmt;
   double   openPrice;
   double   ask;
   double   bid;
};
MqlTradeResult results[];
OrderInfo   orderList[];
input int   maxDelay = 2;
int filehanle;
input string inputFilePath = "input_iceberg.csv";
string outputFilePath = "iceberg_Output.csv";
input int inp_TP = 100; 
input int inp_SL = 100; 
enum tmode{Local,TradeServer,GMT};
input tmode TimeMode = Local;
string cmnt = "Iceberg1v1_0_7";
//+------------------------------------------------------------------+
//| Expert initialization function                                   |Common\Files\iceberg.csv
//+------------------------------------------------------------------+

int OnInit() {
//---
    csv = new CSVIO(inputFilePath,true,true,CSV_MODE_MEMORY);
    csv.load();
    int rows = csv.getRowsCount();
    ArrayResize(results,rows,0);
    ArrayResize(orderList,rows,0);
    for(int i=0; i<rows; i++){
      //orderList[i].order      = (int)csv.getCell(i,0);
      //orderList[i].symbol     = (string)csv.getCell(i,4);
      orderList[i].time       = StringToTime(csv.getCell(i,0));
      orderList[i].type       = (string)csv.getCell(i,1);
      orderList[i].size       = (double)csv.getCell(i,2);
      //---
      orderList[i].status     = null;
      orderList[i].sl         = 0;
      orderList[i].tp         = 0;
      orderList[i].retcode    = -1;
      orderList[i].openTime   = 0;
      orderList[i].local      = TimeLocal();
      orderList[i].server     = TimeCurrent();
      orderList[i].gmt        = TimeGMT();
      orderList[i].openPrice  = 0;
      orderList[i].ask        = 0;
      orderList[i].bid        = 0;
    }


   //Comment(
   //   "\nTimeMode ",EnumToString(TimeMode),
   //   "\nnumber of orders: ",rows,
   //   "\nlocal    ",TimeToString(TimeLocal()),
   //   "\nserver   ",TimeToString(TimeCurrent()),
   //   "\ngmt      ",TimeToString(TimeGMT()),
   //"");

return(INIT_SUCCEEDED);
}
//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   
  }
//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
   //csv = new CSVIO(inputFilePath,true,true,CSV_MODE_MEMORY);
   openTrad();

  }
//+------------------------------------------------------------------+
//| openTrad                                                         |
//+------------------------------------------------------------------+
void openTrad(){
   //---
   datetime now = TimeCurrent();
   if(TimeMode == Local)
      now = TimeLocal();
   if(TimeMode == GMT)
      now = TimeGMT();
   //static string lastOrder="",nextOrder="",curentOrder="";
   int size = ArraySize(orderList);
   if(size<=0){return;}
   
   //if(now < orderList[0].time){
   //   lastOrder = "";
   //   curentOrder = "witing";
   //   nextOrder = TimeToString(orderList[0].time);
   //   Comment(
   //      "\nTimeMode ",EnumToString(TimeMode),
   //      "\nlast order-",lastOrder,
   //      "\ncurent order-",curentOrder,
   //      "\nnext order-",nextOrder,
   //      "\nlocal    ",TimeToString(TimeLocal()),
   //      "\nserver   ",TimeToString(TimeCurrent()),
   //      "\ngmt      ",TimeToString(TimeGMT()),
   //   "");
   //   return;
   //}
   
   //if(now > orderList[size-1].time + maxDelay){
   //   lastOrder = TimeToString(orderList[size-1].time)+" "+EnumToString(orderList[size-1].status)+" retcode: "+(string)orderList[size-1].retcode;
   //   curentOrder = "finished";
   //   nextOrder = "";
   //   Comment(
   //      "\nTimeMode ",EnumToString(TimeMode),
   //      "\nlast order-",lastOrder,
   //      "\ncurent order-",curentOrder,
   //      "\nnext order-",nextOrder,
   //      "\nlocal    ",TimeToString(TimeLocal()),
   //      "\nserver   ",TimeToString(TimeCurrent()),
   //      "\ngmt      ",TimeToString(TimeGMT()),
   //   "");
   //   return;
   //}
   
   for(int i=0; i<size; i++)
      if(orderList[i].status==null && now > orderList[i].time + maxDelay)
         orderList[i].status=expired;

   int inx = -1;
   for(int i=0; i<size; i++)
      if(now-orderList[i].time <= maxDelay && now-orderList[i].time >=0){
         inx =i;
         break;
      }
   if(inx <0){return;}
   
   //if(inx==0){
   //   lastOrder = "-";
   //   curentOrder = TimeToString(orderList[0].time)+" "+EnumToString(orderList[0].status)+" retcode: "+(string)orderList[0].retcode;
   //   nextOrder = "last";
   //   if(size>1)
   //      nextOrder = TimeToString(orderList[1].time);
   //}
   
   //if(inx > 0 && inx < size-1){
   //   lastOrder = TimeToString(orderList[inx-1].time)+" "+EnumToString(orderList[inx-1].status)+" retcode: "+(string)orderList[inx-1].retcode;
   //   curentOrder = TimeToString(orderList[inx].time)+" "+EnumToString(orderList[inx].status)+" retcode: "+(string)orderList[inx].retcode;
   //   nextOrder = TimeToString(orderList[inx+1].time);
   //}
   
   //if(inx==size-1){
   //   lastOrder = "first";
   //   if(size>1)
   //      lastOrder = TimeToString(orderList[inx-1].time)+" "+EnumToString(orderList[inx-1].status)+" retcode: "+(string)orderList[inx-1].retcode;
   //   curentOrder = TimeToString(orderList[inx].time)+" "+EnumToString(orderList[inx].status)+" retcode: "+(string)orderList[inx].retcode;
   //   nextOrder = "last";
   //}
   //Comment(
   //   "\nTimeMode ",EnumToString(TimeMode),
   //   "\nlast order-",lastOrder,
   //   "\ncurent order-",curentOrder,
   //   "\nnext order-",nextOrder,
   //   "\nlocal    ",TimeToString(TimeLocal()),
   //   "\nserver   ",TimeToString(TimeCurrent()),
   //   "\ngmt      ",TimeToString(TimeGMT()),
   //"");

   
   //if(now<orderList[inx].time)
   //   return;

   double lotSize = orderList[inx].size;
   double m_SL = ((double)inp_SL)*Point();
   double m_TP = ((double)inp_TP)*Point();
      
   orderList[inx].openTime    = now;
   orderList[inx].local       = TimeLocal();
   orderList[inx].server      = TimeCurrent();
   orderList[inx].gmt         = TimeGMT();
   orderList[inx].ask         = SymbolInfoDouble(_Symbol,SYMBOL_ASK);
   orderList[inx].bid         = SymbolInfoDouble(_Symbol,SYMBOL_BID);
   
   if(orderList[inx].status == null || orderList[inx].status == failed)
      if(orderList[inx].type == "sell")
         if(trade.Sell(lotSize,_Symbol,SymbolInfoDouble(_Symbol,SYMBOL_BID),SymbolInfoDouble(_Symbol,SYMBOL_ASK)+ m_SL,SymbolInfoDouble(_Symbol,SYMBOL_BID)- m_TP,cmnt)){
            trade.Result(results[inx]);
            orderList[inx].status      = opened;
            orderList[inx].retcode     = (int)results[inx].retcode;
            orderList[inx].openPrice   = results[inx].price;
         }
         else{
            trade.Result(results[inx]);
            orderList[inx].status      = failed;
            orderList[inx].retcode     = (int)results[inx].retcode;
            orderList[inx].openPrice   = orderList[inx].bid;
            //printf("order "+(string)inx+" failed, retcode: "+(string)results[inx].retcode);
         }
   //---
   if(orderList[inx].status == null || orderList[inx].status == failed)
      if(orderList[inx].type == "buy")
         if(trade.Buy(lotSize,_Symbol,SymbolInfoDouble(_Symbol,SYMBOL_ASK),SymbolInfoDouble(_Symbol,SYMBOL_BID)- m_SL,SymbolInfoDouble(_Symbol,SYMBOL_ASK)+ m_TP,cmnt)){
            trade.Result(results[inx]);
            orderList[inx].status      = opened;
            orderList[inx].retcode     = (int)results[inx].retcode;
            orderList[inx].openPrice   = results[inx].price;
         }
         else{
            trade.Result(results[inx]);
            orderList[inx].status      = failed;
            orderList[inx].retcode     = (int)results[inx].retcode;
            orderList[inx].openPrice   = orderList[inx].ask;
            //printf("order "+(string)inx+" failed, retcode: "+(string)results[inx].retcode);
         }
   //---
//    filehanle = FileOpen(outputFilePath,FILE_WRITE|FILE_CSV|FILE_COMMON);
//    FileWrite(filehanle
//               //,"order"
//               //,"symbol"
//               ,"time"
//               ,"type"
//               ,"size"
//               ,"sl"
//               ,"tp"
//               //---
//               ,"status"
//               ,"retcode"
//               ,"openTime"
//               ,"local"
//               ,"server"
//               ,"gmt"
//               ,"openPrice"
//               ,"ask"
//               ,"bid"
//               );
//              
//   for(int i=0; i<inx; i++)
//      FileWrite(filehanle
//               //,orderList[i].order
//               //,orderList[i].symbol
//               ,orderList[i].time
//               ,orderList[i].type
//               ,orderList[i].size
//               ,orderList[i].sl
//               ,orderList[i].tp
//               //---
//               ,EnumToString(orderList[i].status)
//               ,orderList[i].retcode
//               ,orderList[i].openTime
//               ,orderList[i].local
//               ,orderList[i].server
//               ,orderList[i].gmt
//               ,orderList[i].openPrice
//               ,orderList[i].ask
//               ,orderList[i].bid
//               );
//   FileClose(filehanle);
}