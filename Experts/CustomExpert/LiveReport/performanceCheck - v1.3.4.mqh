//+------------------------------------------------------------------+
//|                                             performanceCheck.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"

//+------------------------------------------------------------------+
//| defines                                                          |
//+------------------------------------------------------------------+

//---
struct dealsDataStruct
{
   ulong    closeTicket;
   datetime closeTime;
   ulong    openTicket;
   datetime openTime;
   double   profit;
   string   comnt;
   string   type;
   double   balanc;
   int      HoldingTimeH;
   double   lotSize;
   double   openPrice;
   int   conseqTrade;
};

struct equityDataStruct
{
   datetime time;
   double   equity;
};

struct reportDataStruct
{
datetime Time;
double Balance;
double Equity;

double profitFactor_Week;
double profitFactor_Month;
double profitFactor_Year;

int tradeQty_Day;
int tradeQty_Week;
int tradeQty_Month;
int tradeQty_Year;

double buyWinRate_Week;
double buyWinRate_Month;
double buyWinRate_Year;

double sellWinRate_Week;
double sellWinRate_Month;
double sellWinRate_Year;

double WinRate_Week;
double WinRate_Month;
double WinRate_Year;

double equityMDDp_Week;
double equityMDDp_Month;
double equityMDDp_Year;

double balanceMDDp_Week;
double balanceMDDp_Month;
double balanceMDDp_Year;

int conseqWinTrade;
int conseqLossTrade;

int maxHoldingTime;
double largestLossValue;
};

//+------------------------------------------------------------------+

class performanceCheckClass
{
   private:
      //--- settings
      //int                  magicNumber;
      string               symbol;
      int                  timeframe;
      double               initialDeposit;
      datetime             startFrom;
      reportDataStruct     checkList;
      int                   newReportEveryMinutes;
      //--- performance parameters 
      //---
      dealsDataStruct      dealsData[];
      equityDataStruct     equityData[];
      reportDataStruct     reportData[];
      bool                 saveReportsToCSV;
      bool                 saveHistoryToCSV;
   public:
      //void onTrade();
      void onTick();
      void report(datetime inp_time);
      void saveReportToCsv();
      //--- data History
      //---
      performanceCheckClass(
                           string         inp_symbol, 
                           int            inp_timeframe,
                           double         inp_initialDeposit,
                           datetime       inp_startFrom,
                           int            inp_newReportEveryMinutes,
                           reportDataStruct&     inp_checkList,
                           bool           inp_saveReportsToCSV,
                           bool           inp_saveHistoryToCSV
                           //---
                           );
//+------------------------------------------------------------------+
   private:
      void dealsCheck();
      bool commentCheck(string inp_comment);
      void equityInit();
      void alarm();
      double profCal(dealsDataStruct& inp_dealsData[], int inp_i, datetime inp_time);
      double profCalHelperP(double inp_lot, double p1, double p2, int inp_shif);
      double profCalHelperS(double inp_lot, datetime inp_t1, datetime inp_t2, string inp_type);
      int houresCal(datetime inp_t1, datetime inp_t2);
      bool tradeTime(datetime inp_t);
      void equityUpdate();
      //datetime GetPreviousStartTime(string inp_per , datetime inp_current);
      
      double balanceMDDp(const dealsDataStruct & inp_deals[]);
      double equityMDDp(const equityDataStruct & inp_equity[]);
      
   double   profitFactor(const dealsDataStruct & inp_deals[]);
   int      tradeQty(const dealsDataStruct & inp_deals[]);
   double   buyWinRate(const dealsDataStruct & inp_deals[]);
   double   sellWinRate(const dealsDataStruct & inp_deals[]);
   double   WinRate(const dealsDataStruct & inp_deals[]);
   };
//+------------------------------------------------------------------+
//|   performanceCheckClass                                          |
//+------------------------------------------------------------------+
void performanceCheckClass::performanceCheckClass(
                           string         inp_symbol, 
                           int            inp_timeframe,
                           double         inp_initialDeposit,
                           datetime       inp_startFrom,
                           int            inp_newReportEveryMinutes,
                           reportDataStruct&     inp_checkList,
                           //---
                           bool           inp_saveReportsToCSV,
                           bool           inp_saveHistoryToCSV
                           )
{
   symbol               = inp_symbol; 
   timeframe            = inp_timeframe;
   initialDeposit       = inp_initialDeposit;
   startFrom            = inp_startFrom;
   checkList            = inp_checkList;
   saveReportsToCSV     = inp_saveReportsToCSV;
   saveHistoryToCSV     = inp_saveHistoryToCSV;
   newReportEveryMinutes = inp_newReportEveryMinutes;
   //---
   Print("---------------------------------------------------- live control ",(string)symbol,(string)timeframe);
   while(!SymbolInfoInteger(symbol, SYMBOL_SELECT)){
      Comment(symbol," SYMBOL_SELECT");
      }
   //while(!SymbolIsSynchronized(symbol)){
   //   Comment(symbol," SymbolIsSynchroniz");
   //   }
//   while(!SeriesInfoInteger(symbol, PERIOD_D1, SERIES_SYNCHRONIZED)){
//      Comment(symbol,(string) PERIOD_D1, " SymbolIsSynchroniz");
//      }
//      
//   while(!SeriesInfoInteger(symbol, PERIOD_M1, SERIES_SYNCHRONIZED)){
//      Comment(symbol,(string) PERIOD_M1, " SymbolIsSynchroniz");
//      }

   dealsCheck();
   equityInit();
   datetime reportsTimes[];
   //---
   
   int reportsTimes_i=0;
   
   while(true){
      reportsTimes_i ++;
      ArrayResize(reportsTimes,reportsTimes_i,0);
      if(iTime(symbol,PERIOD_D1,reportsTimes_i) != 0){
         datetime tim = iTime(symbol,PERIOD_D1,reportsTimes_i)+24*3600-1;
         reportsTimes[reportsTimes_i-1] = tim;
         if(tim<equityData[0].time)break;
      }
   }
   
   ArraySetAsSeries(reportsTimes,true);
   if(reportsTimes.Size()>0){
      for(int i=0; i<(int)reportsTimes.Size(); i++)
         report(reportsTimes[i]);
   }
   else{
      if(iTime(symbol,PERIOD_D1,reportsTimes_i) != 0)
         report(iTime(symbol,PERIOD_D1,0));
      else
         report(TimeCurrent()-24*3600);
   }
}

//+------------------------------------------------------------------+
//|   onTick                                                         |
//+------------------------------------------------------------------+
void performanceCheckClass::onTick(void){
   equityUpdate();
   
}

//+------------------------------------------------------------------+
//|   dealsCheck                                                     |
//+------------------------------------------------------------------+
void performanceCheckClass::dealsCheck()
{
   //Print("---------------------------------------------------- dealsCheck");
   ResetLastError();
   if(!HistorySelect(0, TimeCurrent()+10)) {Print("live control Error: HistorySelect ",(string)symbol,(string)timeframe," err: ",GetLastError());return;}
   if(HistoryDealsTotal() == 0) {Print("live control HistoryDealsTotal() == 0 ",(string)symbol,(string)timeframe);return;}
   //---
   dealsDataStruct m_dealsData[];
   //---
   for(int i=0; i<HistoryDealsTotal(); i++){
      ulong ticket1 = HistoryDealGetTicket(i);
      ulong entery1 = HistoryDealGetInteger(ticket1,DEAL_ENTRY);
      string cmnt1 = HistoryDealGetString(ticket1,DEAL_COMMENT);
      string sym1 = HistoryDealGetString(ticket1,DEAL_SYMBOL);
      
      if(entery1 == DEAL_ENTRY_IN && commentCheck(cmnt1) && sym1==symbol){
         int dealINX = (int)m_dealsData.Size();
         ArrayResize(m_dealsData,dealINX+1,0);
         m_dealsData[dealINX].openTicket = ticket1;
         m_dealsData[dealINX].closeTicket = 0;
         m_dealsData[dealINX].openTime = (datetime)HistoryDealGetInteger(ticket1,DEAL_TIME);
         m_dealsData[dealINX].closeTime = 0;
         m_dealsData[dealINX].profit = 0 ;
         m_dealsData[dealINX].comnt = HistoryDealGetString(ticket1,DEAL_COMMENT);
         m_dealsData[dealINX].type = (HistoryDealGetInteger(ticket1,DEAL_TYPE)==POSITION_TYPE_BUY)?"buy":"sell";
         m_dealsData[dealINX].balanc = initialDeposit;
         m_dealsData[dealINX].HoldingTimeH = 0;
         m_dealsData[dealINX].lotSize = HistoryDealGetDouble(ticket1,DEAL_VOLUME);
         m_dealsData[dealINX].openPrice = HistoryDealGetDouble(ticket1,DEAL_PRICE);
         m_dealsData[dealINX].conseqTrade = 0;
         ulong posID1 = HistoryDealGetInteger(ticket1,DEAL_POSITION_ID);
         

         for(int j=0; j<HistoryDealsTotal(); j++){
            ulong ticket2 = HistoryDealGetTicket(j);
            ulong entery2 = HistoryDealGetInteger(ticket2,DEAL_ENTRY);
            ulong posID2 = HistoryDealGetInteger(ticket2,DEAL_POSITION_ID);
            if(entery2 == DEAL_ENTRY_OUT && posID2 == posID1){
            
               m_dealsData[dealINX].closeTicket = ticket2;
               m_dealsData[dealINX].closeTime = (datetime)HistoryDealGetInteger(ticket2,DEAL_TIME);;
               m_dealsData[dealINX].profit = HistoryDealGetDouble(ticket2,DEAL_PROFIT)
                                       + HistoryDealGetDouble(ticket2,DEAL_COMMISSION)
                                       + HistoryDealGetDouble(ticket1,DEAL_COMMISSION)
                                       + HistoryDealGetDouble(ticket2,DEAL_SWAP);
               m_dealsData[dealINX].HoldingTimeH = houresCal(m_dealsData[dealINX].openTime , m_dealsData[dealINX].closeTime);
               m_dealsData[dealINX].conseqTrade = 0;
               //m_dealsData[dealINX].conseqTrade = (m_dealsData[dealINX].profit>0)?1:-1;
               
            }
         }
      }
   }
   
   if(m_dealsData.Size()<1)return;
   
   if(m_dealsData.Size()>1){
      while(true){
      
         bool sorted = true;
         for(int i=1; i<(int)m_dealsData.Size(); i++)
            if(m_dealsData[i].closeTime!=0 && m_dealsData[i].closeTime<m_dealsData[i-1].closeTime)
               sorted=false;
               
         if(sorted)break;
         dealsDataStruct temp_deal;
         
         for(int i=1; i<(int)m_dealsData.Size(); i++)
            if(m_dealsData[i].closeTime!=0 && m_dealsData[i].closeTime<m_dealsData[i-1].closeTime){
               temp_deal = m_dealsData[i];
               m_dealsData[i] = m_dealsData[i-1];
               m_dealsData[i-1] = temp_deal;
            }
      }
   }
   //--- balance
   
   for(int i=0; i<(int)m_dealsData.Size(); i++)
      for(int j=i; j>=0; j--)
         if(m_dealsData[j].closeTime!=0)
            m_dealsData[i].balanc += m_dealsData[j].profit;
   
   //--- conseq
   for(int i=0; i<(int)m_dealsData.Size(); i++)
      if(m_dealsData[i].closeTime!=0){
         if(m_dealsData[i].profit>0)
            m_dealsData[i].conseqTrade =1;
         if(m_dealsData[i].profit<0)
            m_dealsData[i].conseqTrade =-1;
      }

   
   //if(m_dealsData.Size()>0)
   for(int i=1; i<(int)m_dealsData.Size(); i++){
      for(int j=i-1; j>=0; j--){
      
         if(m_dealsData[i].conseqTrade >0 && m_dealsData[j].conseqTrade >0)
            m_dealsData[i].conseqTrade ++;
         if(m_dealsData[i].conseqTrade >0 && m_dealsData[j].conseqTrade <=0)
            break;
            
         if(m_dealsData[i].conseqTrade <0 && m_dealsData[j].conseqTrade <0)
            m_dealsData[i].conseqTrade --;
         if(m_dealsData[i].conseqTrade <0 && m_dealsData[j].conseqTrade >=0)
            break;
            
      }
   }
   

   //--- open positions
   
   if(m_dealsData.Size()>0)
   for(int i=1; i<(int)m_dealsData.Size(); i++){
      if(m_dealsData[i].closeTime==0){
            string typ = m_dealsData[i].type;
            double prf=0;
            double vlm = m_dealsData[i].lotSize;
            double opn=m_dealsData[i].openPrice;
            double cls=(typ=="buy")?SymbolInfoDouble(symbol,SYMBOL_BID):SymbolInfoDouble(symbol,SYMBOL_ASK);
            
            if(OrderCalcProfit((typ=="buy")?ORDER_TYPE_BUY:ORDER_TYPE_SELL,symbol,vlm,opn,cls,prf))
               m_dealsData[i].profit = prf;
            m_dealsData[i].HoldingTimeH = houresCal(m_dealsData[i].openTime , TimeCurrent());
      }
   }
   
   
   //--- update dealsData
   ArrayResize(dealsData,m_dealsData.Size(),0);
   for(int i=0; i<(int)m_dealsData.Size(); i++)
      dealsData[i] = m_dealsData[i];


}
//+------------------------------------------------------------------+
//|   commentCheck                                                   |
//+------------------------------------------------------------------+
bool performanceCheckClass::commentCheck(string inp_comment){
   bool m_commentCheck = false;
   if(inp_comment==""){return(false);}
   string subString = "/"+(string)(timeframe*60);
   if(StringFind(inp_comment,subString,0)>=0){m_commentCheck = true;}
   //printf("----------------inp_comment "+inp_comment+" subString "+ subString+" return "+(string)StringFind(inp_comment,subString,0));
return(m_commentCheck);}
//+------------------------------------------------------------------+
//|   equityInit                                                     |
//+------------------------------------------------------------------+
void performanceCheckClass::equityInit(void)
{
   //PrintFormat("start creating balance history for %s timeframe %d ",symbol,(int)timeframe);
   dealsCheck();
   if(dealsData.Size()==0){
      ArrayResize(equityData,1,0);
      if(iTime(symbol,PERIOD_M1,0)!=0)
         equityData[0].time = iTime(symbol,PERIOD_M1,0);
      else
         equityData[0].time = TimeCurrent()-60;
      equityData[0].equity = initialDeposit;
      }
   else{
      int size=0;
      
      while(true){
         size++;
         if(iTime(symbol,PERIOD_M1,size) !=0){
         
            ArrayResize(equityData,equityData.Size()+1,0);
            equityData[equityData.Size()-1].time = iTime(symbol,PERIOD_M1,size);
            equityData[equityData.Size()-1].equity = initialDeposit;
            
            if(iTime(symbol,PERIOD_M1,size)<startFrom){break;}
          
         }
      }

      ArraySetAsSeries(equityData,true);
      for(int i=0; i<(int)equityData.Size(); i++){
      //PrintFormat("creating equity history for %s timeframe %d total %d Row %d",symbol,(int)timeframe,(int)equityData.Size(),i+1);
      
         for(int j=0; j<(int)dealsData.Size(); j++){
            //if(dealsData[j].closeTime!=0){
               if(dealsData[j].closeTime<=equityData[i].time && dealsData[j].closeTime!=0){equityData[i].equity += dealsData[j].profit;}
               
               if(dealsData[j].openTime<=equityData[i].time && dealsData[j].closeTime>equityData[i].time)
                     equityData[i].equity += profCal(dealsData,j,equityData[i].time);
                     
               if(dealsData[j].openTime<=equityData[i].time && dealsData[j].closeTime==0){
                  if(MathAbs(equityData[i].time - TimeCurrent())>60 || dealsData[j].profit ==0)
                     equityData[i].equity += profCal(dealsData,j,equityData[i].time);
                  else
                     equityData[i].equity += dealsData[j].profit;
               }
         }
      }
   }
}
//+------------------------------------------------------------------+
//|   equityUpdate                                                   |
//+------------------------------------------------------------------+
void performanceCheckClass::equityUpdate(void)
{
   //if(equityData[equityData.Size()-1].time>=iTime(symbol,PERIOD_M1,1))
   //   return;
   if(TimeCurrent()-equityData[equityData.Size()-1].time <60){return;}
   
   if(iTime(symbol,PERIOD_M1,0)==0){return;}
   
   dealsCheck();
   ArrayResize(equityData,equityData.Size()+1,0);
   int i = (int)equityData.Size()-1;
   equityData[i].time = iTime(symbol,PERIOD_M1,0);
   equityData[i].equity = initialDeposit;
   
   for(int j=0; j<(int)dealsData.Size(); j++){
      if(dealsData[j].closeTime<=equityData[i].time && dealsData[j].closeTime!=0){equityData[i].equity += dealsData[j].profit;}
      if(dealsData[j].openTime<=equityData[i].time && dealsData[j].closeTime>equityData[i].time)
            equityData[i].equity += profCal(dealsData,j,equityData[i].time);
      if(dealsData[j].openTime<=equityData[i].time && dealsData[j].closeTime==0){
         if(MathAbs(equityData[i].time - TimeCurrent())>60 || dealsData[j].profit ==0)
            equityData[i].equity += profCal(dealsData,j,equityData[i].time);
         else
            equityData[i].equity += dealsData[j].profit;
         //---
         
      }
   }
   //---
   
}
//+------------------------------------------------------------------+
//|   report                                                     |
//+------------------------------------------------------------------+
void performanceCheckClass::report(datetime inp_time)
{
   //Print("---------------------------------------------------- report");
   if(equityData.Size()<1){
      PrintFormat("error creating report for %s timeframe %d Row %d equityData.Size()<1",symbol,(int)timeframe,(int)reportData.Size());
      return;}
      
   //if(inp_time >= D'2025.06.13 23:59:54')
   //   DebugBreak();
   
   PrintFormat("creating report for %s timeframe %d Row %d",symbol,(int)timeframe,(int)reportData.Size());
   if(reportData.Size()>0)
      if(TimeCurrent() - reportData[reportData.Size()-1].Time <newReportEveryMinutes*60 )
            return;
   //if(inp_time < equityData[0].time){return;}
   dealsCheck();
   equityUpdate();
   //---
   datetime m_Time = inp_time;

   double   m_Equity = initialDeposit;
   for(int i=0; i<(int)equityData.Size(); i++)
      if(equityData[i].time>=startFrom && equityData[i].time<=inp_time)
         m_Equity = equityData[i].equity;
   
   double   m_Balance = initialDeposit;
   for(int i=0; i<(int)dealsData.Size(); i++)
      if(dealsData[i].openTime>=startFrom && dealsData[i].openTime<=inp_time)
         m_Balance = dealsData[i].balanc;
         
   int      m_conseqWinTrade=0;
   int      m_conseqLossTrade=0;
   int      m_maxHoldingTime=0;
   double   m_largestLossValue=0;
   if(dealsData.Size()>0)
      for(int i=0; i<(int)dealsData.Size(); i++)
         if(dealsData[i].closeTime!=0 && dealsData[i].closeTime<=inp_time){
            m_conseqWinTrade = MathMax(m_conseqWinTrade, dealsData[i].conseqTrade);
            m_conseqLossTrade = MathMin(m_conseqLossTrade, dealsData[i].conseqTrade);
            m_maxHoldingTime = MathMax(m_maxHoldingTime,dealsData[i].HoldingTimeH);
            m_largestLossValue = MathMin(m_largestLossValue,dealsData[i].profit);
         }
   
   double m_profitFactor[4];
   int m_tradeQty[4];
   double m_buyWinRate[4];
   double m_sellWinRate[4];
   double m_WinRate[4];
   double m_equityMDDp[4];
   double m_balanceMDDp[4];
   
   //---
   datetime tDiuration[4][2];
   tDiuration[0][0] = inp_time - 24 * 3600;
   tDiuration[0][1] = inp_time;
   tDiuration[1][0] = inp_time - 7* 24 * 3600;
   tDiuration[1][1] = inp_time;
   tDiuration[2][0] = inp_time - 30* 24 * 3600;
   tDiuration[2][1] = inp_time;
   tDiuration[3][0] = inp_time - 365* 24 * 3600;
   tDiuration[3][1] = inp_time;
   
   //---
   
   for(int i=0; i<4; i++){
      //---
      equityDataStruct equitySlice[];
      dealsDataStruct dealsSlice[];
      //---
      for(int j=0; j<(int)equityData.Size(); j++){
         if(equityData[j].time <=tDiuration[i][1] && equityData[j].time>=tDiuration[i][0]){
            ArrayResize(equitySlice,equitySlice.Size()+1,0);
            equitySlice[equitySlice.Size()-1] = equityData[j];
         }
      }
      //---
      for(int j=0; j<(int)dealsData.Size(); j++){
         if((dealsData[j].closeTime!=0 && dealsData[j].closeTime<=tDiuration[i][1] && dealsData[j].closeTime>=tDiuration[i][0]) || (dealsData[j].openTime<=tDiuration[i][1] && dealsData[j].openTime>=tDiuration[i][0])){
            ArrayResize(dealsSlice,dealsSlice.Size()+1,0);
            dealsSlice[dealsSlice.Size()-1] = dealsData[j];
         }
      }
      //---
      m_profitFactor[i] = profitFactor(dealsSlice);
      m_tradeQty[i] = tradeQty(dealsSlice);
      m_buyWinRate[i] = buyWinRate(dealsSlice);
      m_sellWinRate[i] = sellWinRate(dealsSlice);
      m_WinRate[i] = WinRate(dealsSlice);
      m_equityMDDp[i] = equityMDDp(equitySlice);
      m_balanceMDDp[i] = balanceMDDp(dealsSlice);
   }
   //---
   ArrayResize(reportData,reportData.Size()+1,0);
   reportData[reportData.Size()-1].Time = m_Time;
   reportData[reportData.Size()-1].Balance = m_Balance;
   reportData[reportData.Size()-1].Equity = m_Equity;
   
   reportData[reportData.Size()-1].profitFactor_Week = m_profitFactor[1];
   reportData[reportData.Size()-1].profitFactor_Month = m_profitFactor[2];
   reportData[reportData.Size()-1].profitFactor_Year = m_profitFactor[3];
   
   reportData[reportData.Size()-1].tradeQty_Day = m_tradeQty[0];
   reportData[reportData.Size()-1].tradeQty_Week = m_tradeQty[1];
   reportData[reportData.Size()-1].tradeQty_Month = m_tradeQty[2];
   reportData[reportData.Size()-1].tradeQty_Year = m_tradeQty[3];
   
   reportData[reportData.Size()-1].buyWinRate_Week = m_buyWinRate[1];
   reportData[reportData.Size()-1].buyWinRate_Month = m_buyWinRate[2];
   reportData[reportData.Size()-1].buyWinRate_Year = m_buyWinRate[3];
   
   reportData[reportData.Size()-1].sellWinRate_Week = m_sellWinRate[1];
   reportData[reportData.Size()-1].sellWinRate_Month = m_sellWinRate[2];
   reportData[reportData.Size()-1].sellWinRate_Year = m_sellWinRate[3];
   
   reportData[reportData.Size()-1].WinRate_Week = m_WinRate[1];
   reportData[reportData.Size()-1].WinRate_Month = m_WinRate[2];
   reportData[reportData.Size()-1].WinRate_Year = m_WinRate[3];
   
   reportData[reportData.Size()-1].equityMDDp_Week = m_equityMDDp[1];
   reportData[reportData.Size()-1].equityMDDp_Month = m_equityMDDp[2];
   reportData[reportData.Size()-1].equityMDDp_Year = m_equityMDDp[3];
   
   reportData[reportData.Size()-1].balanceMDDp_Week = m_balanceMDDp[1];
   reportData[reportData.Size()-1].balanceMDDp_Month = m_balanceMDDp[2];
   reportData[reportData.Size()-1].balanceMDDp_Year = m_balanceMDDp[3];
   
   reportData[reportData.Size()-1].conseqWinTrade = m_conseqWinTrade;
   reportData[reportData.Size()-1].conseqLossTrade = m_conseqLossTrade;
   
   reportData[reportData.Size()-1].maxHoldingTime = m_maxHoldingTime;
   reportData[reportData.Size()-1].largestLossValue = m_largestLossValue;
   

   //---
   saveReportToCsv();
   alarm();
}

//+------------------------------------------------------------------+
//|   WinRate                                            | 
//+------------------------------------------------------------------+
void performanceCheckClass::alarm(void)
{
   string m_cmnt= StringFormat("Warning LiveControl for %s timeframe: %d",symbol,(int)timeframe);
   bool alarmDay= (equityData[equityData.Size()-1].time - equityData[0].time) >= 24*3600;
   bool alarmWeek= (equityData[equityData.Size()-1].time - equityData[0].time) >= 7*24*3600;
   bool alarmMonth= (equityData[equityData.Size()-1].time - equityData[0].time) >= 30*24*3600;
   bool alarmYear= (equityData[equityData.Size()-1].time - equityData[0].time) >= 365*24*3600;
   
   
   if(alarmWeek && reportData[reportData.Size()-1].profitFactor_Week < checkList.profitFactor_Week)
      m_cmnt += StringFormat("\nprofit Factor Week: %.2f (<%.2f) ",reportData[reportData.Size()-1].profitFactor_Week,checkList.profitFactor_Week);
   if(alarmMonth && reportData[reportData.Size()-1].profitFactor_Month < checkList.profitFactor_Month)
      m_cmnt += StringFormat("\nprofit Factor Month: %.2f (<%.2f) ",reportData[reportData.Size()-1].profitFactor_Month,checkList.profitFactor_Month);
   if(alarmYear && reportData[reportData.Size()-1].profitFactor_Year < checkList.profitFactor_Year)
      m_cmnt += StringFormat("\nprofit Factor Year: %.2f (<%.2f) ",reportData[reportData.Size()-1].profitFactor_Year,checkList.profitFactor_Year);
   
   if(alarmDay && reportData[reportData.Size()-1].tradeQty_Day < checkList.tradeQty_Day)
      m_cmnt += StringFormat("\ntrade Qty Day: %d (<%d) ",reportData[reportData.Size()-1].tradeQty_Day,checkList.tradeQty_Day);
   if(alarmWeek && reportData[reportData.Size()-1].tradeQty_Week < checkList.tradeQty_Week)
      m_cmnt += StringFormat("\ntrade Qty Week: %d (<%d) ",reportData[reportData.Size()-1].tradeQty_Week,checkList.tradeQty_Week);
   if(alarmMonth && reportData[reportData.Size()-1].tradeQty_Month < checkList.tradeQty_Month)
      m_cmnt += StringFormat("\ntrade Qty Month: %d (<%d) ",reportData[reportData.Size()-1].tradeQty_Month,checkList.tradeQty_Month);
   if(alarmYear && reportData[reportData.Size()-1].tradeQty_Year < checkList.tradeQty_Year)
      m_cmnt += StringFormat("\ntrade Qty Year: %d (<%d) ",reportData[reportData.Size()-1].tradeQty_Year,checkList.tradeQty_Year);
      
   if(alarmWeek && reportData[reportData.Size()-1].buyWinRate_Week < checkList.buyWinRate_Week)
      m_cmnt += StringFormat("\nbuy WinRate Week: %.2f (<%.2f) ",reportData[reportData.Size()-1].buyWinRate_Week,checkList.buyWinRate_Week);
   if(alarmMonth && reportData[reportData.Size()-1].buyWinRate_Month < checkList.buyWinRate_Month)
      m_cmnt += StringFormat("\nbuy WinRate Month: %.2f (<%.2f) ",reportData[reportData.Size()-1].buyWinRate_Month,checkList.buyWinRate_Month);
   if(alarmYear && reportData[reportData.Size()-1].buyWinRate_Week < checkList.buyWinRate_Year)
      m_cmnt += StringFormat("\nbuy WinRate Year: %.2f (<%.2f) ",reportData[reportData.Size()-1].buyWinRate_Year,checkList.buyWinRate_Year);
   
   if(alarmWeek && reportData[reportData.Size()-1].sellWinRate_Week < checkList.sellWinRate_Week)
      m_cmnt += StringFormat("\nsell WinRate Week: %.2f (<%.2f) ",reportData[reportData.Size()-1].sellWinRate_Week,checkList.sellWinRate_Week);
   if(alarmMonth && reportData[reportData.Size()-1].sellWinRate_Month < checkList.sellWinRate_Month)
      m_cmnt += StringFormat("\nsell WinRate Month: %.2f (<%.2f) ",reportData[reportData.Size()-1].sellWinRate_Month,checkList.sellWinRate_Month);
   if(alarmYear && reportData[reportData.Size()-1].sellWinRate_Year < checkList.sellWinRate_Year)
      m_cmnt += StringFormat("\nsell WinRate Year: %.2f (<%.2f) ",reportData[reportData.Size()-1].sellWinRate_Year,checkList.sellWinRate_Year);
   
   if(alarmWeek && reportData[reportData.Size()-1].WinRate_Week < checkList.WinRate_Week)
      m_cmnt += StringFormat("\nWinRate Week: %.2f (<%.2f) ",reportData[reportData.Size()-1].WinRate_Week,checkList.WinRate_Week);
   if(alarmMonth && reportData[reportData.Size()-1].WinRate_Month < checkList.WinRate_Month)
      m_cmnt += StringFormat("\nWinRate Month: %.2f (<%.2f) ",reportData[reportData.Size()-1].WinRate_Month,checkList.WinRate_Month);
   if(alarmYear && reportData[reportData.Size()-1].WinRate_Year < checkList.WinRate_Year)
      m_cmnt += StringFormat("\nWinRate Year: %.2f (<%.2f) ",reportData[reportData.Size()-1].WinRate_Year,checkList.WinRate_Year);
   
   if(alarmWeek && reportData[reportData.Size()-1].equityMDDp_Week > checkList.equityMDDp_Week)
      m_cmnt += StringFormat("\nequity MaxDD% Week: %.2f (>%.2f) ",reportData[reportData.Size()-1].equityMDDp_Week,checkList.equityMDDp_Week);
   if(alarmMonth && reportData[reportData.Size()-1].equityMDDp_Month > checkList.equityMDDp_Month)
      m_cmnt += StringFormat("\nequity MaxDD% Month: %.2f (>%.2f) ",reportData[reportData.Size()-1].equityMDDp_Month,checkList.equityMDDp_Month);
   if(alarmYear && reportData[reportData.Size()-1].equityMDDp_Year > checkList.equityMDDp_Year)
      m_cmnt += StringFormat("\nequity MaxDD% Year: %.2f (>%.2f) ",reportData[reportData.Size()-1].equityMDDp_Year,checkList.equityMDDp_Year);
      
   if(alarmWeek && reportData[reportData.Size()-1].balanceMDDp_Week > checkList.balanceMDDp_Week)
      m_cmnt += StringFormat("\nbalance MaxDD% Week: %.2f (>%.2f) ",reportData[reportData.Size()-1].balanceMDDp_Week,checkList.balanceMDDp_Week);
   if(alarmMonth && reportData[reportData.Size()-1].balanceMDDp_Month > checkList.balanceMDDp_Month)
      m_cmnt += StringFormat("\nbalance MaxDD% Month: %.2f (>%.2f) ",reportData[reportData.Size()-1].balanceMDDp_Month,checkList.balanceMDDp_Month);
   if(alarmYear && reportData[reportData.Size()-1].balanceMDDp_Year > checkList.balanceMDDp_Year)
      m_cmnt += StringFormat("\nbalance MaxDD% Year: %.2f (>%.2f) ",reportData[reportData.Size()-1].balanceMDDp_Year,checkList.balanceMDDp_Year);
      
   if(reportData[reportData.Size()-1].conseqWinTrade < checkList.conseqWinTrade)
      m_cmnt += StringFormat("\nconseq Win Trade: %d (<%d) ",reportData[reportData.Size()-1].conseqWinTrade,checkList.conseqWinTrade);
      
   if(MathAbs(reportData[reportData.Size()-1].conseqLossTrade) > MathAbs(checkList.conseqLossTrade))
      m_cmnt += StringFormat("\nconseq Loos Trade: %d (>%d) ",MathAbs(reportData[reportData.Size()-1].conseqLossTrade),MathAbs(checkList.conseqLossTrade));
      
   if(reportData[reportData.Size()-1].maxHoldingTime > checkList.maxHoldingTime)
      m_cmnt += StringFormat("\nmax Holding Time(H): %d (>%d) ",reportData[reportData.Size()-1].maxHoldingTime,checkList.maxHoldingTime);
      
   if(MathAbs(reportData[reportData.Size()-1].largestLossValue) > MathAbs(checkList.largestLossValue))
      m_cmnt += StringFormat("\nlargest Loss Value: %.2f (>%.2f) ",MathAbs(reportData[reportData.Size()-1].largestLossValue),MathAbs(checkList.largestLossValue));
      
   if(m_cmnt== StringFormat("Warning LiveControl for %s timeframe:",symbol,(int)timeframe)){return;}
   
   printf(m_cmnt);
   Alert(m_cmnt);
}
//+------------------------------------------------------------------+
//|   WinRate                                            | 
//+------------------------------------------------------------------+
double performanceCheckClass::WinRate(const dealsDataStruct & inp_deals[])
{
   double   m_winRate = 0.0;
   //---
   if(ArraySize(inp_deals)<1)
      return(0);
   //---
   for(int i=0; i < ArraySize(inp_deals); i++)
      if(inp_deals[i].profit > 0)
         m_winRate +=1;
   if((double)ArraySize(inp_deals)!=0)
   m_winRate = m_winRate / (double)ArraySize(inp_deals);
   
   m_winRate = NormalizeDouble(m_winRate,2);
   
   return(m_winRate);
}
//+------------------------------------------------------------------+
//|   sellWinRate                                            | 
//+------------------------------------------------------------------+
double performanceCheckClass::sellWinRate(const dealsDataStruct & inp_deals[])
{
   double   m_sellWinRate = 0.0;
   double   m_sellTrades = 0.0;
   //---
   if(ArraySize(inp_deals)<1)
      return(0);
   //---
   for(int i=0; i < ArraySize(inp_deals); i++)
      if(inp_deals[i].type=="sell"){
         m_sellTrades +=1;
         if(inp_deals[i].profit > 0)
            m_sellWinRate +=1;
      }
   if(m_sellTrades!=0)
   m_sellWinRate = m_sellWinRate / m_sellTrades;
   
   m_sellWinRate = NormalizeDouble(m_sellWinRate,2);
   
   return(m_sellWinRate);
}
//+------------------------------------------------------------------+
//|   buyWinRate                                            | 
//+------------------------------------------------------------------+
double performanceCheckClass::buyWinRate(const dealsDataStruct & inp_deals[])
{
   double   m_buyWinRate = 0.0;
   double   m_buyTrades = 0.0;
   //---
   if(ArraySize(inp_deals)<1)
      return(0);
   //---
   for(int i=0; i < ArraySize(inp_deals); i++)
      if(inp_deals[i].type=="buy"){
         m_buyTrades +=1;
         if(inp_deals[i].profit > 0 )
            m_buyWinRate +=1;
      }
   if(m_buyTrades!=0)
   m_buyWinRate = m_buyWinRate / m_buyTrades;
   
   m_buyWinRate = NormalizeDouble(m_buyWinRate,2);
   
   return(m_buyWinRate);
}
//+------------------------------------------------------------------+
//|   tradeQty                                            | 
//+------------------------------------------------------------------+
int performanceCheckClass::tradeQty(const dealsDataStruct & inp_deals[])
{
   int m_tradeQty = (int)inp_deals.Size();
return(m_tradeQty);}
//+------------------------------------------------------------------+
//|   profitFactor                                            | 
//+------------------------------------------------------------------+
double performanceCheckClass::profitFactor(const dealsDataStruct & inp_deals[])
{
   double   m_profitFactor = 0.0;
   double   m_grossProfit = 0.0;
   double   m_grossLoss = 0.0;
   if(ArraySize(inp_deals)<1)
      return(0);
   //---
   for(int i=0; i < ArraySize(inp_deals); i++){
      if(inp_deals[i].profit > 0)
         m_grossProfit += inp_deals[i].profit;
      if(inp_deals[i].profit < 0)
         m_grossLoss -= inp_deals[i].profit;
   }
   if(m_grossLoss !=0)
      m_profitFactor = m_grossProfit / m_grossLoss;
      
   m_profitFactor = NormalizeDouble(m_profitFactor,2);
   return(m_profitFactor);
}
//+------------------------------------------------------------------+
//|   balanceMaxDrDnPercn                                            | (Maximal Peak - next Minimal Peak) / Maximal Peak
//+------------------------------------------------------------------+
double performanceCheckClass::balanceMDDp(const dealsDataStruct & inp_deals[])
{
   double   m_balanceMaxDrDnPercn = 0.0;
   double   m_dropFromPastMax[];
   //---
   ArrayResize(m_dropFromPastMax,ArraySize(inp_deals));
   ArrayInitialize(m_dropFromPastMax,0);
   //---
   for(int i=0; i<ArraySize(inp_deals); i++)
      if(inp_deals[i].closeTime!=0){
         double m_pastMax = 0.0;
         for(int j=i; j>=0; j-- )
            m_pastMax = MathMax(m_pastMax,inp_deals[j].balanc);
         if(m_pastMax - inp_deals[i].balanc >0)
            m_dropFromPastMax[i] = 100*(m_pastMax - inp_deals[i].balanc)/m_pastMax;
      }
   //---
   for(int i=0; i<ArraySize(inp_deals); i++)
      m_balanceMaxDrDnPercn = MathMax(m_balanceMaxDrDnPercn,m_dropFromPastMax[i]);
   //---
   ArrayFree(m_dropFromPastMax);   
   m_balanceMaxDrDnPercn = NormalizeDouble(m_balanceMaxDrDnPercn,2);
   //---
   return(m_balanceMaxDrDnPercn);
}
//+------------------------------------------------------------------+
//|   equityMDDp                                            | (Maximal Peak - next Minimal Peak) / Maximal Peak
//+------------------------------------------------------------------+
double performanceCheckClass::equityMDDp(const equityDataStruct &inp_equityReport[]){
   double   m_equityMaxDrDn = 0.0;
   double   m_dropFromPastMax[];
   double   m_pastMax[];
   //---
   ArrayResize(m_dropFromPastMax,ArraySize(inp_equityReport));
   ArrayInitialize(m_dropFromPastMax,0);
   ArrayResize(m_pastMax,ArraySize(inp_equityReport));
   ArrayInitialize(m_pastMax,0);
   //---
   for(int i=0; i<ArraySize(inp_equityReport); i++){
      for(int j=i; j>=0; j-- )
         m_pastMax[i] = MathMax(m_pastMax[i],inp_equityReport[j].equity);
   }
   for(int i=0; i<ArraySize(inp_equityReport); i++)
      m_dropFromPastMax[i] = 100*(m_pastMax[i] - inp_equityReport[i].equity)/m_pastMax[i];
   //---
   for(int i=0; i<ArraySize(inp_equityReport); i++)
      m_equityMaxDrDn = MathMax(m_equityMaxDrDn,m_dropFromPastMax[i]);
   //---
   ArrayFree(m_dropFromPastMax);  
   m_equityMaxDrDn = NormalizeDouble(m_equityMaxDrDn,2); 
   //---
   return(m_equityMaxDrDn);
}

//+------------------------------------------------------------------+
//|   maxHouresCal                                                   |
//+------------------------------------------------------------------+
int performanceCheckClass::houresCal(datetime inp_t1, datetime inp_t2){
   int houres=0;
   datetime t1 = inp_t1, t2 = inp_t2;
   if(inp_t1>inp_t2){t1 = inp_t2; t2 = inp_t1;}
   if(MathAbs(t1 - t2)<3600){return(0);}
   while(true){
      t1 += 3600;
      if(t1>=t2 || t1>TimeCurrent())break;
      if(!tradeTime(t1))continue;
      houres++;
   }
return(houres);}
//+------------------------------------------------------------------+
bool performanceCheckClass::tradeTime(datetime inp_t){
   bool trade_time = false;
   MqlDateTime now;
   TimeToStruct(inp_t,now);
   long start=-1,end=-1;
   
   int iday = now.day_of_week;
   switch(iday){
      case 0:SymbolInfoSessionTrade(symbol,SUNDAY,0,start,end);break;
      case 1:SymbolInfoSessionTrade(symbol,MONDAY,0,start,end);break;
      case 2:SymbolInfoSessionTrade(symbol,TUESDAY,0,start,end);break;
      case 3:SymbolInfoSessionTrade(symbol,WEDNESDAY,0,start,end);break;
      case 4:SymbolInfoSessionTrade(symbol,THURSDAY,0,start,end);break;
      case 5:start=0;end=0;break;
      case 6:start=0;end=0;break;
   }

   if(start>=0 && end>=0)
      if(now.hour*3600+now.min*60+now.sec >start && now.hour*3600+now.min*60+now.sec <end)
         trade_time=true;
   
   return(trade_time);
}
//+------------------------------------------------------------------+
//|   profCal                                                        |
//+------------------------------------------------------------------+
double performanceCheckClass::profCal(dealsDataStruct& inp_dealsData[], int inp_i, datetime inp_time){
   
   if(inp_dealsData[inp_i].closeTicket==0){
      PositionSelectByTicket(inp_dealsData[inp_i].openTicket);
      return(PositionGetDouble(POSITION_PROFIT)+PositionGetDouble(POSITION_SWAP));
      }
   int shif= iBarShift(symbol,PERIOD_M1,inp_time,false);
   double candlelow=iLow(symbol,PERIOD_M1,shif);
   double candlehigh=iHigh(symbol,PERIOD_M1,shif);
   
   double prof=0;
   if(inp_dealsData[inp_i].type == "sell")
       prof= profCalHelperP(inp_dealsData[inp_i].lotSize, inp_dealsData[inp_i].openPrice,candlehigh,shif)
                 +profCalHelperS(inp_dealsData[inp_i].lotSize, inp_dealsData[inp_i].openTime, inp_time,inp_dealsData[inp_i].type);
   if(inp_dealsData[inp_i].type == "buy")
       prof= profCalHelperP(inp_dealsData[inp_i].lotSize, inp_dealsData[inp_i].openPrice,candlelow,shif)
                 +profCalHelperS(inp_dealsData[inp_i].lotSize, inp_dealsData[inp_i].openTime, inp_time,inp_dealsData[inp_i].type);


return(prof);}
//---
double performanceCheckClass::profCalHelperP(double inp_lot, double p1, double p2, int inp_shif){
   double m_profCalHelperP =0;
   if(p1<=0 || p2<=0) return(0);
   double a = SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE);
   double b = MathAbs(p1-p2);
   if(symbol == "EURUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "GBPUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "USDCHF") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "XAUUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "BRENT.CMD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "NZDJPY") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDJPY",PERIOD_M1,inp_shif);
   if(symbol == "AUDCAD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDCAD",PERIOD_M1,inp_shif);
   if(symbol == "USDJPY") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);

   if(symbol == "AUDUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "AUDCHF") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDCHF",PERIOD_M1,inp_shif);
   if(symbol == "AUDJPY") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDJPY",PERIOD_M1,inp_shif);
   if(symbol == "AUDNZD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("NZDUSD",PERIOD_M1,inp_shif);
   if(symbol == "AUDSGD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDSGD",PERIOD_M1,inp_shif);
   if(symbol == "AUS.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("AUDUSD",PERIOD_M1,inp_shif);
   
   if(symbol == "BCHUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "BTCUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "BUND.TR") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("EURUSD",PERIOD_M1,inp_shif);
   if(symbol == "CADCHF") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDCHF",PERIOD_M1,inp_shif);

   if(symbol == "CADHKD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("USDHKG",PERIOD_M1,inp_shif);
   if(symbol == "CADJPY") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("USDJPY",PERIOD_M1,inp_shif);
   if(symbol == "CHE.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("USDCHF",PERIOD_M1,inp_shif);
   if(symbol == "CHFJPY") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("USDJPY",PERIOD_M1,inp_shif);
   if(symbol == "CHFSGD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("USDSGD",PERIOD_M1,inp_shif);

   if(symbol == "CHI.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "COCOA.CMD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "COFFEE.CMD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "COPPER.CMD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "COTTON.CMD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;

   if(symbol == "DEU.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("EURUSD",PERIOD_M1,inp_shif);
   if(symbol == "DIESEL.CMD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "DOLLAR.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "DSHUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "EOSUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;

   if(symbol == "ESP.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("EURUSD",PERIOD_M1,inp_shif);
   if(symbol == "ETHUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "EURAUD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("AUDUSD",PERIOD_M1,inp_shif);
   if(symbol == "EURCAD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDCAD",PERIOD_M1,inp_shif);
   if(symbol == "EURCHF") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDCHF",PERIOD_M1,inp_shif);

   if(symbol == "EURCZK") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDCZK",PERIOD_M1,inp_shif);
   if(symbol == "EURDKK") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDDKK",PERIOD_M1,inp_shif);
   if(symbol == "EURGBP") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("GBPUSD",PERIOD_M1,inp_shif);
   if(symbol == "EURHKD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDHKG",PERIOD_M1,inp_shif);
   if(symbol == "EURHUF") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDHUF",PERIOD_M1,inp_shif);
   if(symbol == "EURJPY") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDJPY",PERIOD_M1,inp_shif);
   if(symbol == "EURNOK") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDNOK",PERIOD_M1,inp_shif);
   if(symbol == "EURNZD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("NZDUSD",PERIOD_M1,inp_shif);
   if(symbol == "EURPLN") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDPLN",PERIOD_M1,inp_shif);
   if(symbol == "EURSEK") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDSEK",PERIOD_M1,inp_shif);
   if(symbol == "EURSGD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDSGD",PERIOD_M1,inp_shif);
   if(symbol == "EURTRY") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDTRY",PERIOD_M1,inp_shif);
   if(symbol == "EUS.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("EURUSD",PERIOD_M1,inp_shif);
   if(symbol == "FRA.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("EURUSD",PERIOD_M1,inp_shif);
   if(symbol == "GAS.CMD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;

   if(symbol == "GBPAUD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("AUDUSD",PERIOD_M1,inp_shif);
   if(symbol == "GBPCAD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDCAD",PERIOD_M1,inp_shif);
   if(symbol == "GBPCHF") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDCHF",PERIOD_M1,inp_shif);
   if(symbol == "GBPJPY") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDJPY",PERIOD_M1,inp_shif);
   if(symbol == "GBPNZD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("NZDUSD",PERIOD_M1,inp_shif);

   if(symbol == "GBR.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("GBPUSD",PERIOD_M1,inp_shif);
   if(symbol == "HKDJPY") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDJPY",PERIOD_M1,inp_shif);
   if(symbol == "HKG.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDHKG",PERIOD_M1,inp_shif);
   if(symbol == "IND.IDX") m_profCalHelperP = 0;
   if(symbol == "JPN.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDJPY",PERIOD_M1,inp_shif);
   if(symbol == "LIGHT.CMD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "LTCUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "NLD.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("EURUSD",PERIOD_M1,inp_shif);
   if(symbol == "NZDCAD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDCAD",PERIOD_M1,inp_shif);
   if(symbol == "NZDCHF") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDCHF",PERIOD_M1,inp_shif);
   if(symbol == "NZDUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "OJUICE.CMD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "PLN.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDPLN",PERIOD_M1,inp_shif);
   if(symbol == "SGD.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDSGD",PERIOD_M1,inp_shif);

   if(symbol == "SGDJPY") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDJPY",PERIOD_M1,inp_shif);
   if(symbol == "SOA.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDZAR",PERIOD_M1,inp_shif);
   if(symbol == "SOYBEAN.CMD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "SUGAR.CMD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "TRXUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;

   if(symbol == "TRYJPY") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDJPY",PERIOD_M1,inp_shif);
   if(symbol == "UKGILT.TR") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot*iOpen("GBPUSD",PERIOD_M1,inp_shif);
   if(symbol == "USA30.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "USA500.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "USATECH.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;

   if(symbol == "USC2000.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "USDCAD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USDCNH") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USDCZK") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USDDKK") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);

   if(symbol == "USDHKD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USDHUF") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USDILS") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USDMXN") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USDNOK") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);

   if(symbol == "USDPLN") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USDRON") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USDSEK") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USDSGD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USDTHB") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USDTRY") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USDZAR") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen(symbol,PERIOD_M1,inp_shif);
   if(symbol == "USTBOND.TR") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "VOL.IDX") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "XAGUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;


   if(symbol == "XLMUSD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "XPD.CMD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "XPT.CMD") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot;
   if(symbol == "ZARJPY") m_profCalHelperP = MathAbs(p1-p2)*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*inp_lot/iOpen("USDJPY",PERIOD_M1,inp_shif);


return(m_profCalHelperP);}
//---
double performanceCheckClass::profCalHelperS(double inp_lot, datetime inp_t1, datetime inp_t2, string inp_type){
   datetime t1,t2;
   t1=inp_t1; t2=inp_t2;
   if(t1>t2){t1=inp_t2; t2=inp_t1;}
   
   double m_profCalHelperS =0;
   MqlDateTime tt1,tt2;
   TimeToStruct(t1,tt1);
   TimeToStruct(t2,tt2);
   if(tt1.year == tt2.year && tt1.day_of_year == tt2.day_of_year){return(0);}
   int days=0;
   double sCounter=0;
   while(true){
      if(tt1.year == tt2.year && tt1.day_of_year == tt2.day_of_year){break;}
      days++;
      datetime d1 = t1 + days*24*3600;
      TimeToStruct(d1,tt1);
      switch(tt1.day_of_week){
         case 0:sCounter+= SymbolInfoDouble(symbol,SYMBOL_SWAP_FRIDAY);break;
         case 1:sCounter+= SymbolInfoDouble(symbol,SYMBOL_SWAP_SATURDAY);break;
         case 2:sCounter+= SymbolInfoDouble(symbol,SYMBOL_SWAP_SUNDAY);break;
         case 3:sCounter+= SymbolInfoDouble(symbol,SYMBOL_SWAP_MONDAY);break;
         case 4:sCounter+= SymbolInfoDouble(symbol,SYMBOL_SWAP_TUESDAY);break;
         case 5:sCounter+= SymbolInfoDouble(symbol,SYMBOL_SWAP_WEDNESDAY);break;
         case 6:sCounter+= SymbolInfoDouble(symbol,SYMBOL_SWAP_THURSDAY);break;
      }
   }
   
   m_profCalHelperS = SymbolInfoDouble(symbol,SYMBOL_SWAP_SHORT)*sCounter*inp_lot*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*SymbolInfoDouble(symbol,SYMBOL_POINT);
   if(inp_type=="buy")
      m_profCalHelperS = SymbolInfoDouble(symbol,SYMBOL_SWAP_LONG)*sCounter*inp_lot*SymbolInfoDouble(symbol,SYMBOL_TRADE_CONTRACT_SIZE)*SymbolInfoDouble(symbol,SYMBOL_POINT);
return(m_profCalHelperS);}

//+------------------------------------------------------------------+
//|   saveReportToCsv                                                |
//+------------------------------------------------------------------+
void performanceCheckClass::saveReportToCsv(){

   string fileName_equityData ="liveControl_Output\\"
                        +"equity\\equity "
                        +(string)symbol+" "
                        +(string)timeframe
                        +".csv";
   string fileName_dealsData = "liveControl_Output\\"
                        +"deals\\deals "
                        +(string)symbol+" "
                        +(string)timeframe
                        +".csv";
   string fileName_reportData = "liveControl_Output\\"
                        +"report "
                        +(string)symbol+" "
                        +(string)timeframe
                        +".csv";
   FileDelete(fileName_equityData,true);
   FileDelete(fileName_dealsData,true);
   FileDelete(fileName_reportData,true);
   //---
   if(saveHistoryToCSV){
      int fileHandle_dealsData = FileOpen(fileName_dealsData,FILE_WRITE|FILE_CSV|FILE_COMMON);
      FileWrite(fileHandle_dealsData
               ,"closeTicket"
               ,"closeTime"
               ,"openTicket"
               ,"openTime"
               ,"profit"
               ,"coment"
               ,"type"
               ,"balanc"
               ,"HoldingTimeH"
               ,"lotSize"
               ,"openPrice"
               ,"conseqTrade"
               );
      //---
      for(int i=0; i<ArraySize(dealsData); i++)
         FileWrite(fileHandle_dealsData
                  ,(string)dealsData[i].closeTicket
                  ,(string)dealsData[i].closeTime
                  ,(string)dealsData[i].openTicket
                  ,(string)dealsData[i].openTime
                  ,(string)dealsData[i].profit
                  ,(string)dealsData[i].comnt
                  ,(string)dealsData[i].type
                  ,(string)dealsData[i].balanc
                  ,(string)dealsData[i].HoldingTimeH
                  ,(string)dealsData[i].lotSize
                  ,(string)dealsData[i].openPrice
                  ,(string)dealsData[i].conseqTrade
                  );
      FileClose(fileHandle_dealsData);   
   }

//---
   if(saveHistoryToCSV){
      int fileHandle_equityData=FileOpen(fileName_equityData,FILE_WRITE|FILE_CSV|FILE_COMMON);
      FileWrite(fileHandle_equityData
               ,"time"
               ,"equity"
               );
      for(int i=0; i<ArraySize(equityData);i++)
         FileWrite(fileHandle_equityData
            ,(string)equityData[i].time
            ,(string)equityData[i].equity
               
                  );
      FileClose(fileHandle_equityData);   
   }

//---
   if(saveReportsToCSV){
      int fileHandle_reportData=FileOpen(fileName_reportData,FILE_WRITE|FILE_CSV|FILE_COMMON);
      FileWrite(fileHandle_reportData
               ,"Time"
               ,"Balance"
               ,"Equity"
               
               ,"profit Factor Week"
               ,"profit Factor Month"
               ,"profit Factor Year"
               
               ,"trade Qty Day"
               ,"trade Qty Week"
               ,"trade Qty Month"
               ,"trade Qty Year"
               
               ,"buy Win Rate Week"
               ,"buy Win Rate Month"
               ,"buy Win Rate Year"
               
               ,"sell Win Rate Week"
               ,"sell Win Rate Month"
               ,"sell Win Rate Year"
               
               ,"Win Rate Week"
               ,"Win Rate Month"
               ,"Win Rate Year"
               
               ,"Relative Equity DD% Week"
               ,"Relative Equity DD% Month"
               ,"Relative Equity DD% Year"
               
               ,"Relative Balance DD% Week"
               ,"Relative Balance DD% Month"
               ,"Relative Balance DD% Year"
               
               ,"conseq Win Trade"
               ,"conseq Loss Trade"
               
               ,"Max Holding time(Hours)"
               ,"Largest loss value"
                              );
               
      for(int i=(int)reportData.Size()-1; i>=0; i--)
         FileWrite(fileHandle_reportData

            ,(string)reportData[i].Time
            ,(string)reportData[i].Balance
            ,(string)reportData[i].Equity
            
            ,(string)reportData[i].profitFactor_Week
            ,(string)reportData[i].profitFactor_Month
            ,(string)reportData[i].profitFactor_Year
            
            ,(string)reportData[i].tradeQty_Day
            ,(string)reportData[i].tradeQty_Week
            ,(string)reportData[i].tradeQty_Month
            ,(string)reportData[i].tradeQty_Year
            
            ,(string)reportData[i].buyWinRate_Week
            ,(string)reportData[i].buyWinRate_Month
            ,(string)reportData[i].buyWinRate_Year

            ,(string)reportData[i].sellWinRate_Week
            ,(string)reportData[i].sellWinRate_Month
            ,(string)reportData[i].sellWinRate_Year
            
            ,(string)reportData[i].WinRate_Week
            ,(string)reportData[i].WinRate_Month
            ,(string)reportData[i].WinRate_Year

            
            ,(string)reportData[i].equityMDDp_Week
            ,(string)reportData[i].equityMDDp_Month
            ,(string)reportData[i].equityMDDp_Year
            
            ,(string)reportData[i].balanceMDDp_Week
            ,(string)reportData[i].balanceMDDp_Month
            ,(string)reportData[i].balanceMDDp_Year
            
            ,(string)reportData[i].conseqWinTrade
            ,(string)reportData[i].conseqLossTrade
            
            ,(string)reportData[i].maxHoldingTime
            ,(string)reportData[i].largestLossValue
            
                  );
      //---
      FileClose(fileHandle_reportData);
   }


}