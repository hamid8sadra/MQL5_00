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
#include "performanceCheck - v1.3.4.mqh"

CTrade trad;
performanceCheckClass* liveControlArrey[];
CSVIO* liveTest;
CSVIO* liveControlCsv;


//---

//string coment[] = {"EA1/300/test","EA2/900/test","EA3/3600/test"};

string Inp_InputFilePath = "liveControl_input.csv";
input datetime Inp_startFrom = D'2025.07.025 00:00:00';
input bool Inp_saveReportsToCSV = true;
input bool Inp_saveHistoryToCSV = true;
input uint NewReportEveryMinutes = 1;
input uint firstReportDelayHoures = 0;
input int OpenRandomTradesHoures = 0;
 bool SingleSymbolTimeframe = true;

struct SymTims{
   string symbol;
   string timframe;
   string coment;
};
SymTims cmnts[];
datetime controlStart = TimeCurrent() + firstReportDelayHoures*3600;


bool LiveControlInit_ = false;
//+------------------------------------------------------------------+
//| Expert initialization function                                   |{"EA1","EA2","EA3"};
//+------------------------------------------------------------------+
int OnInit(void)
  {
  EventSetTimer(NewReportEveryMinutes * 60); 
  
  //if(!LiveControlInit_)
   if(TimeCurrent()>= controlStart){
      LiveControlInit(Inp_InputFilePath,Inp_startFrom,Inp_saveReportsToCSV,NewReportEveryMinutes,Inp_saveHistoryToCSV,SingleSymbolTimeframe);
      LiveControlInit_ = true;
   }

//---
   if(OpenRandomTradesHoures>0 && AccountInfoInteger(ACCOUNT_TRADE_MODE)==ACCOUNT_TRADE_MODE_DEMO){
      liveTest = new CSVIO(Inp_InputFilePath,false,true,CSV_MODE_MEMORY);
      liveTest.load();
      int rows = liveTest.getRowsCount();
      if(rows<=0)
         return(INIT_FAILED);
      if(SingleSymbolTimeframe)
         rows=1;
      ArrayResize(cmnts,rows,0);
      for(int i=0; i<rows; i++){
         cmnts[i].symbol =(string)liveTest.getCell(i,0);
         cmnts[i].timframe =(string)liveTest.getCell(i,1);
         cmnts[i].coment ="EA"+cmnts[i].symbol+"/"+(string)((int)cmnts[i].timframe*60)+"/test";
      }
      delete(liveTest);
   }
//---
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason){
   if(OpenRandomTradesHoures>0 && AccountInfoInteger(ACCOUNT_TRADE_MODE)==ACCOUNT_TRADE_MODE_DEMO){
      for(int i=0;i<PositionsTotal();i++){
         ulong ticek = PositionGetTicket(i);
         trad.PositionClose(ticek);
      }
   }
      for(int i=0; i< ArraySize(liveControlArrey); i++)
         liveControlArrey[i].report(TimeCurrent());
      for(long i=0; i<liveControlArrey.Size();i++)
         delete (liveControlArrey[i]);
}
//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick(void)
  {
//---
   static datetime lastentery = TimeCurrent();
   static int symtim = 0;
   static int typ = 0;
   if(OpenRandomTradesHoures>0 && AccountInfoInteger(ACCOUNT_TRADE_MODE)==ACCOUNT_TRADE_MODE_DEMO)
      if((int)TimeCurrent() - lastentery >= OpenRandomTradesHoures*3600 + OpenRandomTradesHoures*360*(int)(MathRand()/32767)){
         lastentery = TimeCurrent();
         string sym = cmnts[symtim].symbol;
         double lot = SymbolInfoDouble(sym,SYMBOL_VOLUME_MIN);
         double point = SymbolInfoDouble(sym,SYMBOL_POINT);
         double sl = 100 * point + 10*point*(int)(MathRand()/32767);
         double tp = 200 * point + 10*point*(int)(MathRand()/32767);
         string commt = cmnts[symtim].coment;
         typ = MathRand();
         if(typ>=0){
            trad.Buy(lot,sym,0,SymbolInfoDouble(sym,SYMBOL_BID)- sl,SymbolInfoDouble(sym,SYMBOL_ASK)+tp,commt);
            typ=false;
         }
         else{
            trad.Sell(lot,sym,0,SymbolInfoDouble(sym,SYMBOL_ASK)+ sl,SymbolInfoDouble(sym,SYMBOL_BID)-tp,commt);
            typ=false;
         }
         symtim++;
         if(symtim>=(int)cmnts.Size())
            symtim=0;
      }
      
  if(!LiveControlInit_)
   if(TimeCurrent()>= controlStart){
      LiveControlInit(Inp_InputFilePath,Inp_startFrom,Inp_saveReportsToCSV,NewReportEveryMinutes,Inp_saveHistoryToCSV,SingleSymbolTimeframe);
      LiveControlInit_ = true;
   }
   
   if(LiveControlInit_){
      for(int i=0; i< ArraySize(liveControlArrey); i++)
      liveControlArrey[i].onTick();
   }

  }
   
//---performanceCheckClass
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
void OnTimer(){

      //if(LiveControlInit_)
      //   LiveControlReport();
   for(int i=0; i< ArraySize(liveControlArrey); i++)
      liveControlArrey[i].report(TimeCurrent());

//   static int minutes =-1;
//   
//   if(minutes>=(int)NewReportEveryMinutes){
//      minutes =-1;
//      //if(LiveControlInit_)
//         //LiveControlReport();
//      }
//      
//   minutes++;
}
//+------------------------------------------------------------------+
//|   LiveControlInit                                                |
//+------------------------------------------------------------------+
//---
bool LiveControlInit(
                     string         m_InputFilePath, 
                     datetime       m_startFrom,
                     int            m_NewReportEveryMinutes,
                     bool           m_saveReportsToCSV,
                     bool           m_saveHistoryToCSV,
                     bool           m_singleSymbolTimeframe
                     ){
   liveControlCsv = new CSVIO(m_InputFilePath,false,true,CSV_MODE_MEMORY);
    liveControlCsv.load();
    int rows2 = liveControlCsv.getRowsCount();
    if(rows2<=0){printf("fail read csv");return(false);}
    if(m_singleSymbolTimeframe)
      rows2=1;
    ArrayResize(liveControlArrey,rows2,0);
    //---
    
    for(int i=0; i<rows2; i++){
      string   m_symbol                = (string)liveControlCsv.getCell(i,0);
      int      m_timeframe             = (int)liveControlCsv.getCell(i,1);
      double   m_initialDeposit        = (double)liveControlCsv.getCell(i,2);
      
      reportDataStruct  m_checkList;
      
      m_checkList.Time = TimeCurrent();
      m_checkList.Balance = m_initialDeposit;
      m_checkList.Equity = m_initialDeposit;
      
      m_checkList.profitFactor_Week = (double)liveControlCsv.getCell(i,4);
      m_checkList.profitFactor_Month = (double)liveControlCsv.getCell(i,5);
      m_checkList.profitFactor_Year = (double)liveControlCsv.getCell(i,6);
      
      m_checkList.tradeQty_Day = (int)liveControlCsv.getCell(i,7);
      m_checkList.tradeQty_Week = (int)liveControlCsv.getCell(i,8);
      m_checkList.tradeQty_Month = (int)liveControlCsv.getCell(i,9);
      m_checkList.tradeQty_Year = (int)liveControlCsv.getCell(i,10);
      
      m_checkList.buyWinRate_Week = (double)liveControlCsv.getCell(i,11);
      m_checkList.buyWinRate_Month = (double)liveControlCsv.getCell(i,12);
      m_checkList.buyWinRate_Year = (double)liveControlCsv.getCell(i,13);
      
      m_checkList.sellWinRate_Week = (double)liveControlCsv.getCell(i,14);
      m_checkList.sellWinRate_Month = (double)liveControlCsv.getCell(i,15);
      m_checkList.sellWinRate_Year = (double)liveControlCsv.getCell(i,16);
      
      m_checkList.WinRate_Week = (double)liveControlCsv.getCell(i,17);
      m_checkList.WinRate_Month = (double)liveControlCsv.getCell(i,18);
      m_checkList.WinRate_Year = (double)liveControlCsv.getCell(i,19);
      
      m_checkList.equityMDDp_Week = (double)liveControlCsv.getCell(i,26);
      m_checkList.equityMDDp_Month = (double)liveControlCsv.getCell(i,27);
      m_checkList.equityMDDp_Year = (double)liveControlCsv.getCell(i,28);
      
      m_checkList.balanceMDDp_Week = (double)liveControlCsv.getCell(i,29);
      m_checkList.balanceMDDp_Month = (double)liveControlCsv.getCell(i,30);
      m_checkList.balanceMDDp_Year = (double)liveControlCsv.getCell(i,31);
      
      m_checkList.conseqWinTrade = (int)liveControlCsv.getCell(i,32);
      m_checkList.conseqLossTrade = (int)liveControlCsv.getCell(i,33);
      
      m_checkList.maxHoldingTime = (int)liveControlCsv.getCell(i,34);
      m_checkList.largestLossValue = (double)liveControlCsv.getCell(i,36);
      //---
     
printf("live control for ", (string)m_symbol, " ", (string)m_timeframe);
      liveControlArrey[i] = new performanceCheckClass(
                                                m_symbol
                                                ,m_timeframe
                                                ,m_initialDeposit
                                                ,m_startFrom
                                                ,m_NewReportEveryMinutes
                                                ,m_checkList
                                                ,m_saveReportsToCSV
                                                ,m_saveHistoryToCSV
                                                );
                                                
    }
delete(liveControlCsv);
return(true);}
//+------------------------------------------------------------------+
//void LiveControlReport(){
//   for(int i=0; i< ArraySize(liveControlArrey); i++)
//      liveControlArrey[i].report(TimeCurrent());
//}
//+------------------------------------------------------------------+
//void LiveControlOnTick(){
//   for(int i=0; i< ArraySize(liveControlArrey); i++)
//      liveControlArrey[i].onTick();
//}
//+------------------------------------------------------------------+
//void LiveControlOnDeinit(){
//   for(long i=0; i<liveControlArrey.Size();i++)
//      delete (liveControlArrey[i]);
//}