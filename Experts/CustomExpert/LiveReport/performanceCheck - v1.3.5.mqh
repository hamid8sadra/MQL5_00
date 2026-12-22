//+------------------------------------------------------------------+
//|                                                PerformanceChecker.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.3.5"

//+------------------------------------------------------------------+
//| Structures                                                       |
//+------------------------------------------------------------------+

//--- Structure to hold deal-related data
struct DealsData
{
   ulong    closeTicket;
   datetime closeTime;
   ulong    openTicket;
   datetime openTime;
   double   profit;
   string   comment;
   string   type; // "buy" or "sell"
   double   balance;
   int      holdingTimeInHours;
   double   lotSize;
   double   openPrice;
   int      consecutiveTrades;
};

//--- Structure to hold equity-related data
struct EquityData
{
   datetime time;
   double   equity;
};

//--- Structure to hold report-related data
struct ReportData
{
datetime Time;
double Balance;
double Equity;

double profitFactorWeek;
double profitFactorMonth;
double profitFactorYear;

int tradeQuantityDay;
int tradeQuantityWeek;
int tradeQuantityMonth;
int tradeQuantityYear;

double buyWinRateWeek;
double buyWinRateMonth;
double buyWinRateYear;

double sellWinRateWeek;
double sellWinRateMonth;
double sellWinRateYear;

double winRateWeek;
double winRateMonth;
double winRateYear;

double equityMDDpWeek;
double equityMDDpMonth;
double equityMDDpYear;

double balanceMDDpWeek;
double balanceMDDpMonth;
double balanceMDDpYear;

int consecutiveWinningTrades;
int consecutiveLosingTrades;

int maxHoldingTime;
double largestLossValue;
};

//+------------------------------------------------------------------+
//| Class for performance checking                                   |
//+------------------------------------------------------------------+
class PerformanceChecker
{
   private:
      //--- Settings
      string            symbol;
      int               timeframe;
      double            initialDeposit;
      datetime          startFrom;
      ReportData        checkList;
      int               newReportEveryMinutes;
      bool              saveReportsToCSV;
      bool              saveHistoryToCSV;

      //--- Performance parameters
      DealsData         dealsData[];
      EquityData        equityData[];
      ReportData        reportData[];

   public:
      //--- Public methods
      PerformanceChecker(
         string      _symbol,
         int         _timeframe,
         double      _initialDeposit,
         datetime    _startFrom,
         int         _newReportEveryMinutes,
         ReportData& _checkList,
         bool        _saveReportsToCSV,
         bool        _saveHistoryToCSV
      );
      void onTick();
      void report(datetime time);
      void saveReportToCsv();

   private:
      //--- Private methods
      void dealsCheck();
      bool commentCheck(string comment);
      void equityInit();
      void equityUpdate();
      void calculateEquityHistory(datetime time);
      void alarm();
      double profCal(const DealsData& deals, int index, datetime time);
      double profCalHelperP(double lot, double price1, double price2, int shift);
      double profCalHelperS(double lot, datetime time1, datetime time2, string type);
      int houresCal(datetime time1, datetime time2);
      bool tradeTime(datetime time);
      double balanceMDDp(const DealsData& deals[]);
      double equityMDDp(const EquityData& equity[]);
      double profitFactor(const DealsData& deals[]);
      int tradeQty(const DealsData& deals[]);
      double buyWinRate(const DealsData& deals[]);
      double sellWinRate(const DealsData& deals[]);
      double winRate(const DealsData& deals[]);
};

//+------------------------------------------------------------------+
//| PerformanceChecker Constructor                                   |
//+------------------------------------------------------------------+
void PerformanceChecker::PerformanceChecker(
   string      _symbol,
   int         _timeframe,
   double      _initialDeposit,
   datetime    _startFrom,
   int         _newReportEveryMinutes,
   ReportData& _checkList,
   bool        _saveReportsToCSV,
   bool        _saveHistoryToCSV
)
{
   symbol               = _symbol;
   timeframe            = _timeframe;
   initialDeposit       = _initialDeposit;
   startFrom            = _startFrom;
   checkList            = _checkList;
   saveReportsToCSV     = _saveReportsToCSV;
   saveHistoryToCSV     = _saveHistoryToCSV;
   newReportEveryMinutes = _newReportEveryMinutes;

   Print("---------------------------------------------------- live control ",(string)symbol,(string)timeframe);
   while(!SymbolInfoInteger(symbol, SYMBOL_SELECT)) {
      Comment(symbol," SYMBOL_SELECT");
   }

   dealsCheck();
   equityInit();
   
   datetime reportsTimes[];
   int reportsTimesIndex = 0;
   
   while(true) {
      reportsTimesIndex++;
      ArrayResize(reportsTimes, reportsTimesIndex, 0);
      if(iTime(symbol, PERIOD_D1, reportsTimesIndex) != 0) {
         datetime time = iTime(symbol, PERIOD_D1, reportsTimesIndex) + 24*3600-1;
         reportsTimes[reportsTimesIndex-1] = time;
         if(time < equityData[0].time) break;
      }
   }
   
   ArraySetAsSeries(reportsTimes, true);
   
   if(reportsTimes.Size() > 0) {
      for(int i = 0; i < (int)reportsTimes.Size(); i++) {
         report(reportsTimes[i]);
      }
   } else {
      if(iTime(symbol, PERIOD_D1, reportsTimesIndex) != 0) {
         report(iTime(symbol, PERIOD_D1, 0));
      } else {
         report(TimeCurrent() - 24*3600);
      }
   }
}

//+------------------------------------------------------------------+
//| OnTick handler                                                   |
//+------------------------------------------------------------------+
void PerformanceChecker::onTick(void)
{
   equityUpdate();
}

//+------------------------------------------------------------------+
//| Deals Check                                                      |
//+------------------------------------------------------------------+
void PerformanceChecker::dealsCheck()
{
   ResetLastError();
   if(!HistorySelect(0, TimeCurrent() + 10)) {
      Print("live control Error: HistorySelect ", (string)symbol, (string)timeframe, " err: ", GetLastError());
      return;
   }
   if(HistoryDealsTotal() == 0) {
      Print("live control HistoryDealsTotal() == 0 ", (string)symbol, (string)timeframe);
      return;
   }

   DealsData tempDealsData[];
   for(int i = 0; i < HistoryDealsTotal(); i++) {
      ulong ticket1 = HistoryDealGetTicket(i);
      ulong entry1 = HistoryDealGetInteger(ticket1, DEAL_ENTRY);
      string comment1 = HistoryDealGetString(ticket1, DEAL_COMMENT);
      string symbol1 = HistoryDealGetString(ticket1, DEAL_SYMBOL);
      
      if(entry1 == DEAL_ENTRY_IN && commentCheck(comment1) && symbol1 == symbol) {
         int dealIndex = (int)tempDealsData.Size();
         ArrayResize(tempDealsData, dealIndex + 1, 0);
         
         tempDealsData[dealIndex].openTicket = ticket1;
         tempDealsData[dealIndex].closeTicket = 0;
         tempDealsData[dealIndex].openTime = (datetime)HistoryDealGetInteger(ticket1, DEAL_TIME);
         tempDealsData[dealIndex].closeTime = 0;
         tempDealsData[dealIndex].profit = 0;
         tempDealsData[dealIndex].comment = HistoryDealGetString(ticket1, DEAL_COMMENT);
         tempDealsData[dealIndex].type = (HistoryDealGetInteger(ticket1, DEAL_TYPE) == POSITION_TYPE_BUY) ? "buy" : "sell";
         tempDealsData[dealIndex].balance = initialDeposit;
         tempDealsData[dealIndex].holdingTimeInHours = 0;
         tempDealsData[dealIndex].lotSize = HistoryDealGetDouble(ticket1, DEAL_VOLUME);
         tempDealsData[dealIndex].openPrice = HistoryDealGetDouble(ticket1, DEAL_PRICE);
         tempDealsData[dealIndex].consecutiveTrades = 0;
         
         ulong positionID1 = HistoryDealGetInteger(ticket1, DEAL_POSITION_ID);
         
         for(int j = 0; j < HistoryDealsTotal(); j++) {
            ulong ticket2 = HistoryDealGetTicket(j);
            ulong entry2 = HistoryDealGetInteger(ticket2, DEAL_ENTRY);
            ulong positionID2 = HistoryDealGetInteger(ticket2, DEAL_POSITION_ID);
            
            if(entry2 == DEAL_ENTRY_OUT && positionID2 == positionID1) {
               tempDealsData[dealIndex].closeTicket = ticket2;
               tempDealsData[dealIndex].closeTime = (datetime)HistoryDealGetInteger(ticket2, DEAL_TIME);
               tempDealsData[dealIndex].profit = HistoryDealGetDouble(ticket2, DEAL_PROFIT)
                                             + HistoryDealGetDouble(ticket2, DEAL_COMMISSION)
                                             + HistoryDealGetDouble(ticket1, DEAL_COMMISSION)
                                             + HistoryDealGetDouble(ticket2, DEAL_SWAP);
               tempDealsData[dealIndex].holdingTimeInHours = houresCal(tempDealsData[dealIndex].openTime, tempDealsData[dealIndex].closeTime);
               tempDealsData[dealIndex].consecutiveTrades = 0;
            }
         }
      }
   }
   
   if(tempDealsData.Size() < 1) return;
   
   //--- Sort deals by close time
   if(tempDealsData.Size() > 1) {
      for(int i = 0; i < (int)tempDealsData.Size() - 1; i++) {
         for(int j = i + 1; j < (int)tempDealsData.Size(); j++) {
            if(tempDealsData[j].closeTime != 0 && tempDealsData[j].closeTime < tempDealsData[i].closeTime) {
               DealsData tempDeal = tempDealsData[i];
               tempDealsData[i] = tempDealsData[j];
               tempDealsData[j] = tempDeal;
            }
         }
      }
   }
   
   //--- Calculate running balance and consecutive trades
   double currentBalance = initialDeposit;
   for(int i = 0; i < (int)tempDealsData.Size(); i++) {
      if(tempDealsData[i].closeTime != 0) {
         currentBalance += tempDealsData[i].profit;
      }
      tempDealsData[i].balance = currentBalance;
      
      if(tempDealsData[i].closeTime != 0) {
         if(tempDealsData[i].profit > 0) {
            tempDealsData[i].consecutiveTrades = 1;
         } else if(tempDealsData[i].profit < 0) {
            tempDealsData[i].consecutiveTrades = -1;
         }
      }
   }
   
   for(int i = 1; i < (int)tempDealsData.Size(); i++) {
      if(tempDealsData[i].consecutiveTrades > 0 && tempDealsData[i-1].consecutiveTrades > 0) {
         tempDealsData[i].consecutiveTrades = tempDealsData[i-1].consecutiveTrades + 1;
      } else if(tempDealsData[i].consecutiveTrades < 0 && tempDealsData[i-1].consecutiveTrades < 0) {
         tempDealsData[i].consecutiveTrades = tempDealsData[i-1].consecutiveTrades - 1;
      }
   }
   
   //--- Update open positions
   for(int i = 0; i < (int)tempDealsData.Size(); i++) {
      if(tempDealsData[i].closeTime == 0) {
         string type = tempDealsData[i].type;
         double profit = 0;
         double volume = tempDealsData[i].lotSize;
         double openPrice = tempDealsData[i].openPrice;
         double closePrice = (type == "buy") ? SymbolInfoDouble(symbol, SYMBOL_BID) : SymbolInfoDouble(symbol, SYMBOL_ASK);
         if(OrderCalcProfit((type == "buy") ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, symbol, volume, openPrice, closePrice, profit)) {
            tempDealsData[i].profit = profit;
         }
         tempDealsData[i].holdingTimeInHours = houresCal(tempDealsData[i].openTime, TimeCurrent());
      }
   }
   
   //--- Update dealsData
   ArrayResize(dealsData, tempDealsData.Size(), 0);
   for(int i = 0; i < (int)tempDealsData.Size(); i++) {
      dealsData[i] = tempDealsData[i];
   }
}

//+------------------------------------------------------------------+
//| Comment Check                                                    |
//+------------------------------------------------------------------+
bool PerformanceChecker::commentCheck(string comment)
{
   bool isValid = false;
   if(comment == "") {
      return(false);
   }
   string timeframeSubstring = "/" + (string)(timeframe * 60);
   if(StringFind(comment, timeframeSubstring, 0) >= 0) {
      isValid = true;
   }
   return(isValid);
}

//+------------------------------------------------------------------+
//| Equity Init                                                      |
//+------------------------------------------------------------------+
void PerformanceChecker::equityInit(void)
{
   dealsCheck();
   if(dealsData.Size() == 0) {
      ArrayResize(equityData, 1, 0);
      if(iTime(symbol, PERIOD_M1, 0) != 0) {
         equityData[0].time = iTime(symbol, PERIOD_M1, 0);
      } else {
         equityData[0].time = TimeCurrent() - 60;
      }
      equityData[0].equity = initialDeposit;
   } else {
      int size = 0;
      while(true) {
         size++;
         if(iTime(symbol, PERIOD_M1, size) != 0) {
            ArrayResize(equityData, equityData.Size() + 1, 0);
            equityData[equityData.Size() - 1].time = iTime(symbol, PERIOD_M1, size);
            equityData[equityData.Size() - 1].equity = initialDeposit;
            
            if(iTime(symbol, PERIOD_M1, size) < startFrom) {
               break;
            }
         }
      }

      ArraySetAsSeries(equityData, true);
      
      for(int i = 0; i < (int)equityData.Size(); i++) {
         calculateEquityHistory(equityData[i].time);
      }
   }
}

//+------------------------------------------------------------------+
//| Equity Update                                                    |
//+------------------------------------------------------------------+
void PerformanceChecker::equityUpdate(void)
{
   if(TimeCurrent() - equityData[equityData.Size() - 1].time < 60) {
      return;
   }
   
   if(iTime(symbol, PERIOD_M1, 0) == 0) {
      return;
   }
   
   dealsCheck();
   ArrayResize(equityData, equityData.Size() + 1, 0);
   int index = (int)equityData.Size() - 1;
   equityData[index].time = iTime(symbol, PERIOD_M1, 0);
   calculateEquityHistory(equityData[index].time);
}

//+------------------------------------------------------------------+
//| Calculate Equity History Helper                                  |
//+------------------------------------------------------------------+
void PerformanceChecker::calculateEquityHistory(datetime time)
{
   int index = (int)equityData.Size() - 1;
   equityData[index].equity = initialDeposit;
   
   for(int j = 0; j < (int)dealsData.Size(); j++) {
      if(dealsData[j].closeTime <= time && dealsData[j].closeTime != 0) {
         equityData[index].equity += dealsData[j].profit;
      }
      if(dealsData[j].openTime <= time && dealsData[j].closeTime > time) {
         equityData[index].equity += profCal(dealsData, j, time);
      }
      if(dealsData[j].openTime <= time && dealsData[j].closeTime == 0) {
         if(MathAbs(time - TimeCurrent()) > 60 || dealsData[j].profit == 0) {
            equityData[index].equity += profCal(dealsData, j, time);
         } else {
            equityData[index].equity += dealsData[j].profit;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Report                                                           |
//+------------------------------------------------------------------+
void PerformanceChecker::report(datetime time)
{
   if(equityData.Size() < 1) {
      PrintFormat("error creating report for %s timeframe %d Row %d equityData.Size()<1", symbol, (int)timeframe, (int)reportData.Size());
      return;
   }

   PrintFormat("creating report for %s timeframe %d Row %d", symbol, (int)timeframe, (int)reportData.Size());
   if(reportData.Size() > 0) {
      if(TimeCurrent() - reportData[reportData.Size()-1].Time < newReportEveryMinutes * 60) {
         return;
      }
   }
   
   dealsCheck();
   equityUpdate();
   
   datetime m_Time = time;

   double m_Equity = initialDeposit;
   for(int i = 0; i < (int)equityData.Size(); i++) {
      if(equityData[i].time >= startFrom && equityData[i].time <= time) {
         m_Equity = equityData[i].equity;
      }
   }

   double m_Balance = initialDeposit;
   for(int i = 0; i < (int)dealsData.Size(); i++) {
      if(dealsData[i].openTime >= startFrom && dealsData[i].openTime <= time) {
         m_Balance = dealsData[i].balance;
      }
   }

   int    m_consecutiveWinningTrades = 0;
   int    m_consecutiveLosingTrades  = 0;
   int    m_maxHoldingTime           = 0;
   double m_largestLossValue         = 0;
   
   if(dealsData.Size() > 0) {
      for(int i = 0; i < (int)dealsData.Size(); i++) {
         if(dealsData[i].closeTime != 0 && dealsData[i].closeTime <= time) {
            m_consecutiveWinningTrades = MathMax(m_consecutiveWinningTrades, dealsData[i].consecutiveTrades);
            m_consecutiveLosingTrades  = MathMin(m_consecutiveLosingTrades, dealsData[i].consecutiveTrades);
            m_maxHoldingTime           = MathMax(m_maxHoldingTime, dealsData[i].holdingTimeInHours);
            m_largestLossValue         = MathMin(m_largestLossValue, dealsData[i].profit);
         }
      }
   }
   
   double m_profitFactor[4];
   int    m_tradeQty[4];
   double m_buyWinRate[4];
   double m_sellWinRate[4];
   double m_winRate[4];
   double m_equityMDDp[4];
   double m_balanceMDDp[4];
   
   datetime timeDurations[4][2];
   timeDurations[0][0] = time - 24 * 3600;
   timeDurations[0][1] = time;
   timeDurations[1][0] = time - 7 * 24 * 3600;
   timeDurations[1][1] = time;
   timeDurations[2][0] = time - 30 * 24 * 3600;
   timeDurations[2][1] = time;
   timeDurations[3][0] = time - 365 * 24 * 3600;
   timeDurations[3][1] = time;
   
   for(int i = 0; i < 4; i++) {
      EquityData equitySlice[];
      DealsData dealsSlice[];
      
      for(int j = 0; j < (int)equityData.Size(); j++) {
         if(equityData[j].time <= timeDurations[i][1] && equityData[j].time >= timeDurations[i][0]) {
            ArrayResize(equitySlice, equitySlice.Size() + 1, 0);
            equitySlice[equitySlice.Size() - 1] = equityData[j];
         }
      }
      
      for(int j = 0; j < (int)dealsData.Size(); j++) {
         if((dealsData[j].closeTime != 0 && dealsData[j].closeTime <= timeDurations[i][1] && dealsData[j].closeTime >= timeDurations[i][0]) || (dealsData[j].openTime <= timeDurations[i][1] && dealsData[j].openTime >= timeDurations[i][0])) {
            ArrayResize(dealsSlice, dealsSlice.Size() + 1, 0);
            dealsSlice[dealsSlice.Size() - 1] = dealsData[j];
         }
      }
      
      m_profitFactor[i] = profitFactor(dealsSlice);
      m_tradeQty[i] = tradeQty(dealsSlice);
      m_buyWinRate[i] = buyWinRate(dealsSlice);
      m_sellWinRate[i] = sellWinRate(dealsSlice);
      m_winRate[i] = winRate(dealsSlice);
      m_equityMDDp[i] = equityMDDp(equitySlice);
      m_balanceMDDp[i] = balanceMDDp(dealsSlice);
   }

   ArrayResize(reportData, reportData.Size() + 1, 0);
   int newReportIndex = (int)reportData.Size() - 1;
   reportData[newReportIndex].Time = m_Time;
   reportData[newReportIndex].Balance = m_Balance;
   reportData[newReportIndex].Equity = m_Equity;
   
   reportData[newReportIndex].profitFactorWeek = m_profitFactor[1];
   reportData[newReportIndex].profitFactorMonth = m_profitFactor[2];
   reportData[newReportIndex].profitFactorYear = m_profitFactor[3];
   
   reportData[newReportIndex].tradeQuantityDay = m_tradeQty[0];
   reportData[newReportIndex].tradeQuantityWeek = m_tradeQty[1];
   reportData[newReportIndex].tradeQuantityMonth = m_tradeQty[2];
   reportData[newReportIndex].tradeQuantityYear = m_tradeQty[3];
   
   reportData[newReportIndex].buyWinRateWeek = m_buyWinRate[1];
   reportData[newReportIndex].buyWinRateMonth = m_buyWinRate[2];
   reportData[newReportIndex].buyWinRateYear = m_buyWinRate[3];
   
   reportData[newReportIndex].sellWinRateWeek = m_sellWinRate[1];
   reportData[newReportIndex].sellWinRateMonth = m_sellWinRate[2];
   reportData[newReportIndex].sellWinRateYear = m_sellWinRate[3];
   
   reportData[newReportIndex].winRateWeek = m_winRate[1];
   reportData[newReportIndex].winRateMonth = m_winRate[2];
   reportData[newReportIndex].winRateYear = m_winRate[3];
   
   reportData[newReportIndex].equityMDDpWeek = m_equityMDDp[1];
   reportData[newReportIndex].equityMDDpMonth = m_equityMDDp[2];
   reportData[newReportIndex].equityMDDpYear = m_equityMDDp[3];
   
   reportData[newReportIndex].balanceMDDpWeek = m_balanceMDDp[1];
   reportData[newReportIndex].balanceMDDpMonth = m_balanceMDDp[2];
   reportData[newReportIndex].balanceMDDpYear = m_balanceMDDp[3];
   
   reportData[newReportIndex].consecutiveWinningTrades = m_consecutiveWinningTrades;
   reportData[newReportIndex].consecutiveLosingTrades = m_consecutiveLosingTrades;
   
   reportData[newReportIndex].maxHoldingTime = m_maxHoldingTime;
   reportData[newReportIndex].largestLossValue = m_largestLossValue;
   
   saveReportToCsv();
   alarm();
}

//+------------------------------------------------------------------+
//| Alarm                                                            |
//+------------------------------------------------------------------+
void PerformanceChecker::alarm(void)
{
   string message = StringFormat("Warning LiveControl for %s timeframe: %d", symbol, (int)timeframe);
   bool alarmDay   = (equityData[equityData.Size() - 1].time - equityData[0].time) >= 24 * 3600;
   bool alarmWeek  = (equityData[equityData.Size() - 1].time - equityData[0].time) >= 7 * 24 * 3600;
   bool alarmMonth = (equityData[equityData.Size() - 1].time - equityData[0].time) >= 30 * 24 * 3600;
   bool alarmYear  = (equityData[equityData.Size() - 1].time - equityData[0].time) >= 365 * 24 * 3600;
   
   int lastReportIndex = (int)reportData.Size() - 1;
   
   if(alarmWeek && reportData[lastReportIndex].profitFactorWeek < checkList.profitFactorWeek)
      message += StringFormat("\nProfit Factor Week: %.2f (<%.2f) ", reportData[lastReportIndex].profitFactorWeek, checkList.profitFactorWeek);
   if(alarmMonth && reportData[lastReportIndex].profitFactorMonth < checkList.profitFactorMonth)
      message += StringFormat("\nProfit Factor Month: %.2f (<%.2f) ", reportData[lastReportIndex].profitFactorMonth, checkList.profitFactorMonth);
   if(alarmYear && reportData[lastReportIndex].profitFactorYear < checkList.profitFactorYear)
      message += StringFormat("\nProfit Factor Year: %.2f (<%.2f) ", reportData[lastReportIndex].profitFactorYear, checkList.profitFactorYear);
   
   if(alarmDay && reportData[lastReportIndex].tradeQuantityDay < checkList.tradeQuantityDay)
      message += StringFormat("\nTrade Quantity Day: %d (<%d) ", reportData[lastReportIndex].tradeQuantityDay, checkList.tradeQuantityDay);
   if(alarmWeek && reportData[lastReportIndex].tradeQuantityWeek < checkList.tradeQuantityWeek)
      message += StringFormat("\nTrade Quantity Week: %d (<%d) ", reportData[lastReportIndex].tradeQuantityWeek, checkList.tradeQuantityWeek);
   if(alarmMonth && reportData[lastReportIndex].tradeQuantityMonth < checkList.tradeQuantityMonth)
      message += StringFormat("\nTrade Quantity Month: %d (<%d) ", reportData[lastReportIndex].tradeQuantityMonth, checkList.tradeQuantityMonth);
   if(alarmYear && reportData[lastReportIndex].tradeQuantityYear < checkList.tradeQuantityYear)
      message += StringFormat("\nTrade Quantity Year: %d (<%d) ", reportData[lastReportIndex].tradeQuantityYear, checkList.tradeQuantityYear);
   
   if(alarmWeek && reportData[lastReportIndex].buyWinRateWeek < checkList.buyWinRateWeek)
      message += StringFormat("\nBuy Win Rate Week: %.2f (<%.2f) ", reportData[lastReportIndex].buyWinRateWeek, checkList.buyWinRateWeek);
   if(alarmMonth && reportData[lastReportIndex].buyWinRateMonth < checkList.buyWinRateMonth)
      message += StringFormat("\nBuy Win Rate Month: %.2f (<%.2f) ", reportData[lastReportIndex].buyWinRateMonth, checkList.buyWinRateMonth);
   if(alarmYear && reportData[lastReportIndex].buyWinRateYear < checkList.buyWinRateYear)
      message += StringFormat("\nBuy Win Rate Year: %.2f (<%.2f) ", reportData[lastReportIndex].buyWinRateYear, checkList.buyWinRateYear);
   
   if(alarmWeek && reportData[lastReportIndex].sellWinRateWeek < checkList.sellWinRateWeek)
      message += StringFormat("\nSell Win Rate Week: %.2f (<%.2f) ", reportData[lastReportIndex].sellWinRateWeek, checkList.sellWinRateWeek);
   if(alarmMonth && reportData[lastReportIndex].sellWinRateMonth < checkList.sellWinRateMonth)
      message += StringFormat("\nSell Win Rate Month: %.2f (<%.2f) ", reportData[lastReportIndex].sellWinRateMonth, checkList.sellWinRateMonth);
   if(alarmYear && reportData[lastReportIndex].sellWinRateYear < checkList.sellWinRateYear)
      message += StringFormat("\nSell Win Rate Year: %.2f (<%.2f) ", reportData[lastReportIndex].sellWinRateYear, checkList.sellWinRateYear);
   
   if(alarmWeek && reportData[lastReportIndex].winRateWeek < checkList.winRateWeek)
      message += StringFormat("\nWin Rate Week: %.2f (<%.2f) ", reportData[lastReportIndex].winRateWeek, checkList.winRateWeek);
   if(alarmMonth && reportData[lastReportIndex].winRateMonth < checkList.winRateMonth)
      message += StringFormat("\nWin Rate Month: %.2f (<%.2f) ", reportData[lastReportIndex].winRateMonth, checkList.winRateMonth);
   if(alarmYear && reportData[lastReportIndex].winRateYear < checkList.winRateYear)
      message += StringFormat("\nWin Rate Year: %.2f (<%.2f) ", reportData[lastReportIndex].winRateYear, checkList.winRateYear);
   
   if(alarmWeek && reportData[lastReportIndex].equityMDDpWeek > checkList.equityMDDpWeek)
      message += StringFormat("\nEquity Max DDp Week: %.2f (>%.2f) ", reportData[lastReportIndex].equityMDDpWeek, checkList.equityMDDpWeek);
   if(alarmMonth && reportData[lastReportIndex].equityMDDpMonth > checkList.equityMDDpMonth)
      message += StringFormat("\nEquity Max DDp Month: %.2f (>%.2f) ", reportData[lastReportIndex].equityMDDpMonth, checkList.equityMDDpMonth);
   if(alarmYear && reportData[lastReportIndex].equityMDDpYear > checkList.equityMDDpYear)
      message += StringFormat("\nEquity Max DDp Year: %.2f (>%.2f) ", reportData[lastReportIndex].equityMDDpYear, checkList.equityMDDpYear);
   
   if(alarmWeek && reportData[lastReportIndex].balanceMDDpWeek > checkList.balanceMDDpWeek)
      message += StringFormat("\nBalance Max DDp Week: %.2f (>%.2f) ", reportData[lastReportIndex].balanceMDDpWeek, checkList.balanceMDDpWeek);
   if(alarmMonth && reportData[lastReportIndex].balanceMDDpMonth > checkList.balanceMDDpMonth)
      message += StringFormat("\nBalance Max DDp Month: %.2f (>%.2f) ", reportData[lastReportIndex].balanceMDDpMonth, checkList.balanceMDDpMonth);
   if(alarmYear && reportData[lastReportIndex].balanceMDDpYear > checkList.balanceMDDpYear)
      message += StringFormat("\nBalance Max DDp Year: %.2f (>%.2f) ", reportData[lastReportIndex].balanceMDDpYear, checkList.balanceMDDpYear);
   
   if(reportData[lastReportIndex].consecutiveWinningTrades < checkList.consecutiveWinningTrades)
      message += StringFormat("\nConsecutive Win Trades: %d (<%d) ", reportData[lastReportIndex].consecutiveWinningTrades, checkList.consecutiveWinningTrades);
   if(MathAbs(reportData[lastReportIndex].consecutiveLosingTrades) > MathAbs(checkList.consecutiveLosingTrades))
      message += StringFormat("\nConsecutive Loss Trades: %d (>%d) ", MathAbs(reportData[lastReportIndex].consecutiveLosingTrades), MathAbs(checkList.consecutiveLosingTrades));
   
   if(reportData[lastReportIndex].maxHoldingTime > checkList.maxHoldingTime)
      message += StringFormat("\nMax Holding Time(H): %d (>%d) ", reportData[lastReportIndex].maxHoldingTime, checkList.maxHoldingTime);
   if(MathAbs(reportData[lastReportIndex].largestLossValue) > MathAbs(checkList.largestLossValue))
      message += StringFormat("\nLargest Loss Value: %.2f (>%.2f) ", MathAbs(reportData[lastReportIndex].largestLossValue), MathAbs(checkList.largestLossValue));
      
   if(message != StringFormat("Warning LiveControl for %s timeframe: %d", symbol, (int)timeframe)){
      Print(message);
      Comment(message);
   }
}