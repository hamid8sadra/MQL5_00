//+------------------------------------------------------------------+
//|                                                    openTrade.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#include <Trade\Trade.mqh>
#include <CSVIO-v1.0.0.mqh>
CTrade trade;
CSVIO* csv;
enum OrderStatus{null,opened,closed,expired,failed,setSLTP,};

struct OrderInfo{
   datetime time;
   int clas;
   OrderStatus status;
   int      retcode;
};
enum entery {EnterBuy,EnterSell};
input entery posType = EnterBuy;
input double lotSize = 0.1;
input int kNumber = 2;
input int classNumber = 0;
input bool singlePos = true;
MqlTradeResult results[];
OrderInfo   orderList[];
int   maxDelay = 59;
int filehanle;
string inputFilePath = "CsvTrade/EURUSD_Kmean.csv";
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
//---
   if(classNumber>=kNumber)
      ExpertRemove();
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
    static bool load = true;
    while(load){
       csv = new CSVIO(inputFilePath,true,true,CSV_MODE_MEMORY);
       csv.load();
       int rows = csv.getRowsCount();
       int cols = csv.getColsCount();
       if(rows<1)continue;
       if(kNumber>cols) ExpertRemove();
       ArrayResize(results,rows,0);
       ArrayResize(orderList,rows,0);
       for(int i=0; i<rows; i++){
         orderList[i].time       = StringToTime(csv.getCell(i,0));
         orderList[i].clas       = (int)csv.getCell(i,kNumber-1);
         orderList[i].status     = null;
         orderList[i].retcode    = -1;
       }
       load = false;
       delete(csv);
    }
//---
   openTrad();
  }
//+------------------------------------------------------------------+
void openTrad(){
   //---
   static datetime last_time = iTime(_Symbol,PERIOD_M1,0);
   datetime now = iTime(_Symbol,PERIOD_M1,0);
   if(now==last_time) return;
   last_time = now;
   
   int size = ArraySize(orderList);
   if(size<=0){return;}
   
   if(now<orderList[0].time)return;
   if(now>orderList[orderList.Size()-1].time)ExpertRemove();
   
   for(int i=0; i<size; i++)
      if(orderList[i].status==null && now > orderList[i].time + maxDelay)
         orderList[i].status=expired;

   static int last_inx = -1;
   int inx = last_inx;
   
   for(int i=0; i<size; i++)
      if(now-orderList[i].time <= maxDelay && now-orderList[i].time >=0){
         inx =i;
         break;
      }
      
   last_inx=inx;
   
   Comment("class: ",(string)orderList[inx].clas);
   
   if(orderList[inx].clas!=classNumber){
      for(int i=0; i<PositionsTotal(); i++){
         ulong ticket = PositionGetTicket(i);
         trade.PositionClose(ticket);
      }
   }

   if(orderList[inx].clas!=classNumber)
      return;
   
   if(singlePos && PositionsTotal()!=0) return;
   
   if(orderList[inx].status == null || orderList[inx].status == failed)
      if(posType == EnterSell)
         if(trade.Sell(lotSize,_Symbol,SymbolInfoDouble(_Symbol,SYMBOL_BID),0,0,NULL)){
            trade.Result(results[inx]);
            orderList[inx].status      = opened;
            orderList[inx].retcode     = (int)results[inx].retcode;
         }
         else{
            trade.Result(results[inx]);
            orderList[inx].status      = failed;
            orderList[inx].retcode     = (int)results[inx].retcode;
         }
   //---
   if(orderList[inx].status == null || orderList[inx].status == failed)
      if(posType == EnterBuy)
         if(trade.Buy(lotSize,_Symbol,SymbolInfoDouble(_Symbol,SYMBOL_ASK),0,0,NULL)){
            trade.Result(results[inx]);
            orderList[inx].status      = opened;
            orderList[inx].retcode     = (int)results[inx].retcode;
         }
         else{
            trade.Result(results[inx]);
            orderList[inx].status      = failed;
            orderList[inx].retcode     = (int)results[inx].retcode;
         }
}