//+------------------------------------------------------------------+
//|                                                        Final.mq5 |
//|                                                      Mehdi Safar |
//|                  https://www.mql5.com/en/users/lzurawski1/seller |
//+------------------------------------------------------------------+
#property copyright "Mehdi Safar"
#property link      "https://www.mql5.com/en/users/lzurawski1/seller"
#property version   "1.00"
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
// Delete normalize volume function in Open buy(sell) function because expert take trade with unexpected lot.
#include <StdLibErr.mqh>
#include <Trade\PositionInfo.mqh>
#include <Trade\Trade.mqh>
#include <Trade\SymbolInfo.mqh>
#include <Trade\AccountInfo.mqh>
#include <Trade\DealInfo.mqh>
#include <Trade\OrderInfo.mqh>
#include <Expert\Money\MoneyFixedMargin.mqh>

CPositionInfo  m_position;                   // trade position object
CTrade         m_trade;                      // trading object
CSymbolInfo    m_symbol;                     // symbol info object
CAccountInfo   m_account;                    // account info wrapper
CDealInfo      m_deal;                       // deals object
COrderInfo     m_order;                      // pending orders object
CMoneyFixedMargin *m_money;


enum ENUM_LOT_OR_RISK
  {
   Fix =0,   // (Fix) Constant lot
   Auto=1,   // (Auto)Increase in lot proportional to the increase in equity
   Risk=2    // (Risk)Risk in percent of free margin
  };

enum ENUM_MARTINGLE_OR_PRPORTIONAL
  {
   ONLY_ONE=0,      // ONLY ONE     trade  open for each recovery distance
   PROPORTIONAL=1,  // PROPORTIONAL trades open for each recovery distance
   MARTINGLE=2      // MARTINGLE    trades open for each recovery distance
  };
input bool tc=true;
//INPUTS
input group  "Main Settings"
input string   InpComment            = "Rango";                           // Trade Comment
input ulong    m_magic               = 369;                               // magic number
input bool     InpPrintLog           = true;                              // Print log
input bool     InpBuyTrades          = true;                              // Buy  Trades
input bool     InpSellTrades         = true;                              // Sell Trades
input ulong    m_slippage            = 10;                                // slippage
input string   TradeSymbols          = "ALL";                             // Symbol(NZDCAD) Or Symbols(AUDCAD|AUDNZD|...) Or ALL Or CURRENT
input int      InpNumberOfMaxSymbolsOpenPositions  = 28;                  // The maximum number of symbols for trade at the same time
input bool     AvoidTradingSameCurrencies          = false;               // Check correlatin of symbols for trade
input bool     InpTradeOnNewBar                    = false;               // Trade On New Bar
input bool     InpTradeAfterDif                    = true;                // Creating a time difference between two trades
input long     timediff                            = 40000;               // Time difference between two trades(in second)
input bool     HideIndicators = true;                                     // Hide Indicators

input group  "Money Management"
input ushort   InpStopLoss           = 2000;                              // Stop Loss(in points)
input ushort   InpTakeProfit         = 2000;                              // Take Profit(in points)
input bool     InpUseTrailing        = true;                              // Use Trailing stop
input ushort   InpMinProfitTSL       = 200;                               // Minimum profit to start trailing stop(in points)
input ushort   InpTrailingStop       = 50;                                // Trailing Stop(in points)
input ushort   InpTrailingStep       = 20;                                // Trailing Step(in points)
input ENUM_LOT_OR_RISK InpLotOrRisk  = Auto;                              // Money management: Fix Or Auto Or Risk
input double   InpVolumeLotOrRisk    = 100;                               // For Fix :(0.01,0.02,..) , Auto :(100,200,..) , Risk :(1,2,...,100)
input double   InpStartLot           = 0.01;                              // Start Lot(0.01,0.02,..)If Money Management==Auto
input double   InpMaxLot             = 10;                                // Maximum trade lot
input bool     InpUseSpreadFilter    = false;                             // Use spread filter to trade
input int      InpSpreadPts          = 80;                                // Max spread(in points)

input group  "RSI Settings"
input bool                 Inp_RSI_Use                 = true;            // RSI: Use indicator
input int                  Inp_RSI_ma_period           = 14;              // RSI: averaging period
input double               Inp_RSI_Up_Level            = 80;              // RSI: Up Level
input double               Inp_RSI_Down_Level          = 20;              // RSI: Down Level
input ENUM_APPLIED_PRICE   Inp_RSI_applied_price       = PRICE_CLOSE;     // RSI: type of volume
input ENUM_TIMEFRAMES      Inp_RSI_TimeFrame           = PERIOD_H1;       // RSI: time frame

input group  "MA Settings"
input bool                 Inp_MA_Use                  = true;            // MA: Use Moving Average Cross
input ushort               SMA                         = 2;               // MA: Fast Moving Average Period
input ushort               BMA                         = 5;               // MA: Slow Moving Average Period
input ENUM_APPLIED_PRICE   Inp_MA_applied_price        = PRICE_CLOSE;     // MA: Type Of Volume
input ENUM_TIMEFRAMES      Inp_MA_TimeFrame            = PERIOD_H1;       // MA: Time Frame
input ENUM_MA_METHOD       Inp_MA_METHOD               = MODE_EMA;        // MA: Moving Average Mode

input group  "Recovery Mode"
input bool     InpRecovery                   = true;                      // Use Recovery Mode
input ushort   InpSLIfUsingRecovery          = 5500;                      // Stop Loss If Using recovery mode(in points)
input ushort   InpNumberOfRecoveryTrades     = 30;                        // Maximum Number Of  recovery trades
string         RecoveryTradesComment         = InpComment + "-Recovery";  // Recovery Trades Comment
input ushort   InpRecoveryTradeDistance      = 1000;                      // Recovery Trades Distance(in points)
input ENUM_MARTINGLE_OR_PRPORTIONAL InpRecoveryManagement = MARTINGLE;    // Recovery money management: Only One OR Proportional OR Martingle
input bool     InpUseTrailingSLForRecoveryFullwin  = false;
input bool     InpUseTrailingSLForRecovery         = true;                // Use Trailing Stop Loss In Recovery Trades
input int      InpNumberOfPosition           = 1;                         // Number Of Positions That After they Active trailing stop for recovery trades
input ushort   InpMinProfitTSLR              = 100;                       // Minimum profit to start trailing stop for recovery trades(in points)
input ushort   InpRecoveryTrailingStop       = 50;                        // Recovery Trailing Stop(in points)
input ushort   InpRecoveryTrailingStep       = 30;                        // Recovery Trailing Step(in points)

input group  "Dynamic Recovery"
input bool     InpUseDynamicLevelsForRecovery          = true;            // Use Dynamic Levels For recovery trades

input string   ExponentialMovinaverage                 = "Use EMA for recovery trades";
input bool     InpUseEmaForDynamicRecoveryLevels       = true;            // Use EMA for recovery trades
input ushort   DSMA                                    = 5;               // DMA: Fast Moving Average Period
input ushort   DBMA                                    = 15;              // DMA: Slow Moving Average Period
input ENUM_APPLIED_PRICE   Inp_DMA_applied_price       = PRICE_CLOSE;     // DMA: Type Of Volume
input ENUM_TIMEFRAMES      Inp_DMA_TimeFrame           = PERIOD_H1;       // DMA: Time Frame
input ENUM_MA_METHOD       Inp_DMA_METHOD              = MODE_EMA;        // DMA: Moving Average Mode
//stoch
input string   STOCHASTIC                              = "Use Stochastic for recovery trades";
input bool     InpUseStochForDynamicRecoveryLevels     = true;            // Use Stochastic for recovery trades
input int                  Inp_Stoch_KPeriod           = 50;              // Stochastic: Stoch_KPeriod
input int                  Inp_Stoch_dPeriod           = 10;              // Stochastic: Stoch_DPeriod
input int                  Inp_Stoch_Slowing           = 3;               // Stochastic: Stoch_Slowing
input double               Inp_Stoch_Upper_Level       = 94;              // Stochastic: Up Level
input double               Inp_Stoch_Downer_Level      = 6;               // Stochastic: Down Level
input double               Inp_Stoch_Up_Level          = 90;              // Stochastic: Up Level
input double               Inp_Stoch_Down_Level        = 10;              // Stochastic: Down Level
input ENUM_MA_METHOD       Inp_Stoch_MA_METHOD         = MODE_SMA;        // Stochastic: Moving Average Mode
input ENUM_STO_PRICE       Inp_Stoch_price_field       = STO_LOWHIGH;     // Stochastic: price_field
input ENUM_TIMEFRAMES      Inp_Stoch_TimeFrame         = PERIOD_H1;       // Stochastic: time frame
//bolinger
input string   BOLINGER                                = "Use Bolinger For recovery trades";
input bool     InpUseBolingerForDynamicRecoveryLevels  = true;            // Use Bolinger for recovery trades
input int                  Inp_Bollinger_Ma_Period     = 20;              // Bollinger: Averaging period
input int                  Inp_Bollinger_ma_shift      = 0;               // Bollinger: MA Shift
input double               Inp_Bollinger_Deviation     = 2;               // Bollinger: Deviation
input ENUM_APPLIED_PRICE   Inp_Bollinger_applied_price = PRICE_CLOSE;     // Bollinger: applied of price
input ENUM_TIMEFRAMES      Inp_Bollinger_TimeFrame     = PERIOD_H1;       // Bollinger: time frame

input group  "Trading Times"
input bool   CheckTimesForTrade    = false;                               // Trading on Special Times
input bool   TradeOnMonday         = true;                                // Trade on Monday
input bool   TradeOnTuesday        = true;                                // Trade on Tuesday
input bool   TradeOnWednesday      = true;                                // Trade on Wednesday
input bool   TradeOnThursday       = true;                                // Trade on Thursday
input bool   TradeOnFriday         = true  ;                              // Trade on Friday
input bool   UsingTradingHour      = true;                                // Using Trade Hour
input int    StartHour             = 0;                                   // Start Hour
input int    EndHour               = 24;                                  // End Hour
input bool   NewYearHolidayTrading = false;                               // Trading on NewYear Holiday(23Dec to 7Jan)

//input group "GAP";
bool AvoidTradingAfterGaps              = true;                           // Avoid Trading after Gaps
bool AvoidTradingAfterHiddenGaps        = true;                           // Avoid Trading after hidden Gaps(large candle)
int  HowManyCandlesAfterGaps            = 15;                             // The number of candle must be checked to allow trading After Gaps(in points)
int  InpDistanceGaps                    = 50;                             // Size of Gaps(in points)


//GENERAL GLOBALS
string   suffix;
//string   AllSymbolsString  = "AUDCAD|AUDCHF|AUDJPY|AUDNZD|AUDUSD|CADCHF|CADJPY|CHFJPY|EURAUD|EURCAD|EURCHF|EURGBP|EURJPY|EURNZD|EURUSD|GBPAUD|GBPCAD|GBPCHF|GBPJPY|GBPNZD|GBPUSD|NZDCAD|NZDCHF|NZDJPY|NZDUSD|USDCAD|USDCHF|USDJPY";//"AUDCAD|AUDNZD|AUDUSD|EURAUD|EURCAD|EURGBP|EURNZD|EURUSD|GBPAUD|GBPCAD|GBPNZD|NZDCAD|NZDUSD|USDCAD|USDCHF";
string   AllSymbolsString  = "AUDCAD|AUDJPY|AUDNZD|AUDUSD|CADJPY|EURAUD|EURCAD|EURGBP|EURJPY|EURNZD|EURUSD|GBPAUD|GBPCAD|GBPJPY|GBPNZD|GBPUSD|NZDCAD|NZDJPY|NZDUSD|USDCAD|USDCHF|USDJPY";
int      NumberOfTradeableSymbols;
string   SymbolArray[];
int      TicksReceivedCount               = 0;
double   Long_Short_Lot                   = 0.01;
double   ExtStopLoss                      = 0.0;
double   ExtTakeProfit                    = 0.0;
double   ExtMinProfitTrailingStop         = 0.0;
double   ExtTrailingStop                  = 0.0;
double   ExtTrailingStep                  = 0.0;
double   ExtRecoveryTradeDistance         = 0.0;
double   ExtMinProfitRecoveryTrailingStop = 0.0;
double   ExtRecoveryTrailingStop          = 0.0;
double   ExtRecoveryTrailingStep          = 0.0;
double   ExtDistanceGaps                  = 0.0;
double   m_adjusted_point;                // point value adjusted for 3 or 5 points

//INDICATOR HANDLES
int    handle_iRSI[] ;
int    handle_iSMA[]; // main signal small EMA 2
int    handle_iBMA[]; // main signal big EMA 5

int    handle_iDSMA[]; // dinamic recovery signal small EMA 5
int    handle_iDBMA[]; // dinamic recovery signal big EMA 15
int    handle_iStochastic[];
int    handle_iBollinger[];

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
int OnInit()
  {
   TesterHideIndicators(HideIndicators);
   string sym   = Symbol();
   suffix = StringSubstr(sym,6);
   GlobalVariableSet("OldBalance",AccountInfoDouble(ACCOUNT_BALANCE));
   if(InpTrailingStop!=0 && InpTrailingStep==0 && InpUseTrailing)                         // traling stop normal 
     {
      string err_text= "Trailing is not possible: parameter \"Trailing Step\" is zero!";
      //--- when testing, we will only output to the log about incorrect input parameters
      if(MQLInfoInteger(MQL_TESTER))
        {
         Print(__FUNCTION__,", ERROR: ",err_text);
         return(INIT_FAILED);
        }
      else // if the Expert Advisor is run on the chart, tell the user about the error
        {
         Alert(__FUNCTION__,", ERROR: ",err_text);
         return(INIT_PARAMETERS_INCORRECT);
        }
     }

   if(InpRecoveryTrailingStop!=0 && InpRecoveryTrailingStep==0 && InpUseTrailingSLForRecovery)// traling stop recovery
     {
      string eror_text= "TrailingSLForRecovery is not possible: parameter \"RecoveryTrailing Step\" is zero!";
      //--- when testing, we will only output to the log about incorrect input parameters
      if(MQLInfoInteger(MQL_TESTER))
        {
         Print(__FUNCTION__,", ERROR: ",eror_text);
         return(INIT_FAILED);
        }
      else // if the Expert Advisor is run on the chart, tell the user about the error
        {
         Alert(__FUNCTION__,", ERROR: ",eror_text);
         return(INIT_PARAMETERS_INCORRECT);
        }
     }

   if(TradeSymbols == "CURRENT")  //Override TradeSymbols input variable and use the current chart symbol only
     {
      NumberOfTradeableSymbols = 1;

      ArrayResize(SymbolArray, 1);
      SymbolArray[0] = StringSubstr(Symbol(),0,6);

      Print("EA will process ", SymbolArray[0], " only");
     }
   else
     {
      string TradeSymbolsToUse = "";

      if(TradeSymbols == "ALL")
         TradeSymbolsToUse = AllSymbolsString;
      else
         TradeSymbolsToUse = TradeSymbols;

      //CONVERT TradeSymbolsToUse TO THE STRING ARRAY SymbolArray
      NumberOfTradeableSymbols = StringSplit(TradeSymbolsToUse, '|', SymbolArray);

      Print("EA will process: ", TradeSymbolsToUse);
     }

   for(int SymbolLoop = 0; SymbolLoop < NumberOfTradeableSymbols; SymbolLoop++)
     {
      SymbolSelect(SymbolArray[SymbolLoop]+ suffix,true);
     }

//RESIZE INDICATOR HANDLE ARRAYS
   ResizeIndicatorHandleArrays();

   Print("All arrays sized to accomodate ", NumberOfTradeableSymbols, " symbols");

//INSTANTIATE INDICATOR HANDLES
   if(!SetUpIndicatorHandles())
      return(INIT_FAILED);

   m_trade.SetExpertMagicNumber(m_magic);
   m_trade.SetMarginMode();
   m_trade.SetDeviationInPoints(m_slippage);

   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   Comment("\n\rFinal EA Stopped");
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void OnTick()
  {

//LOOP THROUGH EACH SYMBOL TO CHECK FOR ENTRIES AND EXITS, AND THEN OPEN/CLOSE TRADES AS APPROPRIATE
   for(int SymbolLoop = 0; SymbolLoop < NumberOfTradeableSymbols; SymbolLoop++) // only used on multicurency
     {

      bool buy_signal  =false;
      bool sell_signal =false;
      double level;
      bool Recoverybuy_signal  =false;
      bool Recoverysell_signal =false;

      string CurrentSymbol = SymbolArray[SymbolLoop]+ suffix;

      if(!m_symbol.Name(CurrentSymbol))
         // sets symbol name
         return;

      RefreshRates(); // chart data / varibles data ???
      TuningSymbol(); // digits on syombols on diffrent brokers are diff

      //........  traling stops (need for next step on  recovery) .................................................................................

      if(InpUseTrailing)
         NormalTrailing();

      if(InpUseTrailingSLForRecovery)
         TrailingSLForRecovery();

      if(InpUseTrailingSLForRecoveryFullwin)
         TrailingSLForRecoveryFullwin();
      //........  recovery  .................................................................................

      if(InpRecovery)
         CheckRecoverySignal(SymbolLoop,Recoverybuy_signal,Recoverysell_signal);

      if(Recoverybuy_signal)

         if(FreezeStopsLevels(level)) // for validations

            OpenPositionRecovery(POSITION_TYPE_BUY,level);


      if(Recoverysell_signal)

         if(FreezeStopsLevels(level)) // for validations

            OpenPositionRecovery(POSITION_TYPE_SELL,level);

      //.......  main signal.................................................................................


      CheckSignal(SymbolLoop,buy_signal,sell_signal); // buy_signal,sell_signal bool

      if(buy_signal)

         if(GapFinder(POSITION_TYPE_BUY,CurrentSymbol))

            if(FreezeStopsLevels(level))

               OpenPosition(POSITION_TYPE_BUY,level);


      if(sell_signal)

         if(GapFinder(POSITION_TYPE_SELL,CurrentSymbol))

            if(FreezeStopsLevels(level))

               OpenPosition(POSITION_TYPE_SELL,level);

     }

  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Refreshes the symbol quotes data                                 |
//+------------------------------------------------------------------+
bool RefreshRates(void)
  {
//--- refresh rates
   if(!m_symbol.RefreshRates()) // new bar ????
     {
      Print("RefreshRates error");
      return(false);
     }
//--- protection against the return value of "zero"
   if(m_symbol.Ask()==0 || m_symbol.Bid()==0) // cropt data
      return(false);
//---
   return(true);
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Tuning Symbol                                                    | // digit check
//+------------------------------------------------------------------+
void TuningSymbol()
  {
   m_trade.SetTypeFillingBySymbol(m_symbol.Name());
   int digits_adjust=1;

   if(m_symbol.Name()=="XAUUSD"+suffix)
      if(m_symbol.Digits()==3)
         digits_adjust=10;

   m_adjusted_point=m_symbol.Point()*digits_adjust;
//--- tuning for 3 or 5 digits

   if(InpRecovery)
      ExtStopLoss                   = InpSLIfUsingRecovery          * m_adjusted_point;
   else

      ExtStopLoss                   = InpStopLoss                   * m_adjusted_point;
   ExtTakeProfit                    = InpTakeProfit                 * m_adjusted_point;

   ExtDistanceGaps                  = InpDistanceGaps               * m_adjusted_point;

   ExtMinProfitTrailingStop         = InpMinProfitTSL               * m_adjusted_point;
   ExtTrailingStop                  = InpTrailingStop               * m_adjusted_point;
   ExtTrailingStep                  = InpTrailingStep               * m_adjusted_point;

   ExtRecoveryTradeDistance         = InpRecoveryTradeDistance      * m_adjusted_point;

   ExtMinProfitRecoveryTrailingStop = InpMinProfitTSLR              * m_adjusted_point;
   ExtRecoveryTrailingStop          = InpRecoveryTrailingStop       * m_adjusted_point;
   ExtRecoveryTrailingStep          = InpRecoveryTrailingStep       * m_adjusted_point;

  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Tuning Strategy for each Symbol                                  | cutomise main & recovery signal input for symbols
//+------------------------------------------------------------------+
/*void TuningStrategy()
  {
   string symbol = StringSubstr(m_symbol.Name(),0,6);
   if(symbol=="AUDCAD")
     {
      Inp_RSI_Up_Level            = 73;
      Inp_RSI_Down_Level          = 28;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 350;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="AUDCHF")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="AUDJPY")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="AUDNZD")
     {
      Inp_RSI_Up_Level            = 73;
      Inp_RSI_Down_Level          = 28;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 500;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="AUDUSD")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="CADJPY")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="CADCHF")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="CHFJPY")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="EURAUD")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="EURCAD")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="EURCHF")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="EURGBP")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="EURJPY")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="EURNZD")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="EURUSD")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="GBPAUD")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="GBPCAD")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="GBPCHF")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="GBPJPY")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="GBPNZD")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="GBPUSD")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="NZDCAD")
     {
      Inp_RSI_Up_Level            = 70;
      Inp_RSI_Down_Level          = 30;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 350;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="NZDCHF")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="NZDJPY")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="NZDUSD")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="USDCAD")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="USDCHF")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }
   if(symbol=="USDJPY")
     {
      Inp_RSI_Up_Level            = 80;
      Inp_RSI_Down_Level          = 20;
      SMA                         = 2;
      BMA                         = 5;
      InpRecoveryTradeDistance    = 1000;                       // Recovery Trades Distance, in pips
     }

  }
*/
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Time Check Function                                              |
//+------------------------------------------------------------------+
bool TimeCheck()
  {
   bool Result    = false;
   bool CheckDay  = false;
   bool CheckHour = false;
   MqlDateTime TimeNow;
   TimeToStruct(TimeCurrent(),TimeNow);
// Check day
   if((TimeNow.day_of_week == 1 && TradeOnMonday) ||
      (TimeNow.day_of_week == 2 && TradeOnTuesday) ||
      (TimeNow.day_of_week == 3 && TradeOnWednesday) ||
      (TimeNow.day_of_week == 4 && TradeOnThursday) ||
      (TimeNow.day_of_week == 5 && TradeOnFriday))
      CheckDay = true;
// Check hour
   if(StartHour < EndHour)
      if(TimeNow.hour >= StartHour &&
         TimeNow.hour <= EndHour)
         CheckHour = true;
   if(StartHour > EndHour)
      if(TimeNow.hour >= StartHour ||
         TimeNow.hour <= EndHour)
         CheckHour = true;
   if(StartHour == EndHour)
      if(TimeNow.hour == StartHour)
         CheckHour = true;
// Check All
   if(UsingTradingHour && CheckDay && CheckHour)
      Result = true;
   if(!UsingTradingHour && CheckDay)
      Result = true;
// Check NewYear Holiday Trading
   int month = TimeNow.mon;
   int day   = TimeNow.day;
   int year  = TimeNow.year;
   if(!NewYearHolidayTrading)
      if((month==12 && day>=23)||(month==1 && day<=7))
         Result = false;

   return(Result);
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Gap Finder for open position                                     |
//+------------------------------------------------------------------+
bool GapFinder(const ENUM_POSITION_TYPE pos_type,string symbol)
  {
   bool GapCheck=true;
   double MaxGap = 0;
   double GapH[],GapB[],GapS[];
   ArrayResize(GapH,HowManyCandlesAfterGaps);
   ArrayResize(GapS,HowManyCandlesAfterGaps);
   ArrayResize(GapB,HowManyCandlesAfterGaps);
   for(int i=0; i<HowManyCandlesAfterGaps ; i++)
     {
      double LPB = iLow(symbol,PERIOD_H1,(i+1)); 
      double HPB = iHigh(symbol,PERIOD_H1,i);
      double LPS = iLow(symbol,PERIOD_H1,i);
      double HPS = iHigh(symbol,PERIOD_H1,(i+1));
      double OP  = iOpen(symbol,PERIOD_H1,i);
      double CP  = iClose(symbol,PERIOD_H1,i);

      GapH[i] = NormalizeDouble((HPB-LPS),m_symbol.Digits());
      GapB[i] = NormalizeDouble((LPB-HPB),m_symbol.Digits());
      GapS[i] = NormalizeDouble((LPS-HPS),m_symbol.Digits());
     }

   if(AvoidTradingAfterGaps == true)
     {
      if(pos_type==POSITION_TYPE_BUY)
         MaxGap = GapB[ArrayMaximum(GapB)];
      if(pos_type==POSITION_TYPE_SELL)
         MaxGap = GapS[ArrayMaximum(GapS)];

      if(MaxGap>=(ExtDistanceGaps))
         GapCheck=false;
     }
   double Size[];
   ArrayResize(Size,5);
   int n = ArrayMaximum(GapH);
   int x=0;
   for(int j=n+4; j<=n+8 ; j++)
     {
      double HP = iHigh(symbol,PERIOD_H1,j);
      double LP = iLow(symbol,PERIOD_H1,j);
      Size[x] = NormalizeDouble((HP-LP),m_symbol.Digits());
      x++;
     }
   if(AvoidTradingAfterHiddenGaps == true)
      if(GapH[ArrayMaximum(GapH)]>(2*Size[ArrayMaximum(Size)]))
         GapCheck=false;


   return (GapCheck);
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|Trade in only one symbol at a time                                |
//+------------------------------------------------------------------+
bool MaxPairsWithOpenPositions() // max 5.. symbol at the same time
  {
   bool AllowTrade=true;
   int NumPairs = 0;
   string symbols[];
   for(int i=0 ; i<=PositionsTotal()-1 ; i++)
      if(m_position.SelectByIndex(i)) // selects the position by index for further access to its properties
         if(m_position.Magic()==m_magic)
           {
            string symbol = m_position.Symbol();
            bool exists = false;
            for(int j = 0; j < ArraySize(symbols); j++)
              {
               if(symbols[j] == symbol)
                 {
                  exists = true;
                  // break;
                 }
              }
            if(!exists)
              {
               NumPairs++;
               ArrayResize(symbols, ArraySize(symbols) + 1);
               symbols[ArraySize(symbols) - 1] = symbol;
              }
           }
   if(NumPairs>=InpNumberOfMaxSymbolsOpenPositions)
      AllowTrade=false;

   for(int k = 0; k < ArraySize(symbols); k++)
      if(symbols[k] == m_symbol.Name())
         AllowTrade=true;

   return(AllowTrade);
  }
//+----------------------------------------------------------------------+

//+----------------------------------------------------------------------+
//Correlation:Avoid trading on different symbols with the same currencies|
//+----------------------------------------------------------------------+
bool CorrelationDirect(const ENUM_POSITION_TYPE pos_type) // corr direct / inverse
  {
   bool ResultCor = true;
   string val1="",val2="",val3="",val4="";
   val1=StringSubstr(m_symbol.Name(),0,3);
   val2=StringSubstr(m_symbol.Name(),3,6);
   for(int i=PositionsTotal()-1; i>=0; i--)
     {
      if(m_position.SelectByIndex(i)) // selects the position by index for further access to its properties
         if(m_position.Magic()==m_magic)
            if(m_position.PositionType()==pos_type)
              {
               val3=StringSubstr(m_position.Symbol(),0,3);
               val4=StringSubstr(m_position.Symbol(),3,6);
              }
      if(val1==val3 || val2==val4)
         ResultCor=false;
     }

   return(ResultCor);
  }
//+----------------------------------------------------------------------+
bool CorrelationOpposite(const ENUM_POSITION_TYPE pos_type)
  {
   bool ResultCor = true;
   string val1="",val2="",val3="",val4="";
   val1=StringSubstr(m_symbol.Name(),0,3);
   val2=StringSubstr(m_symbol.Name(),3,6);
   for(int i=PositionsTotal()-1; i>=0; i--)
     {
      if(m_position.SelectByIndex(i)) // selects the position by index for further access to its properties
         if(m_position.Magic()==m_magic)
            if(m_position.PositionType()==pos_type)
              {
               val3=StringSubstr(m_position.Symbol(),0,3);
               val4=StringSubstr(m_position.Symbol(),3,6);
              }
      if(val1==val4 || val2==val3)
         ResultCor=false;
     }

   return(ResultCor);
  }
//+----------------------------------------------------------------------+

//+----------------------------------------------------------------------+
//SpreadExceeded:Avoid trading on big spread                             |
//+----------------------------------------------------------------------+
bool SpreadExceeded(int SymbolLoop)
  {
   bool spreadsignal = true;
   int  symSpread;
   symSpread =(int) SymbolInfoInteger(SymbolArray[SymbolLoop]+ suffix, SYMBOL_SPREAD);

   if(symSpread > InpSpreadPts)
     {
      spreadsignal = false;
     }

   return(spreadsignal);

  }
//+---------------------------------------------------------------------------------+
//Comment(TimeCurrent(),",,,,,,",m_deal.Time(),",,,,,,",TimeCurrent()-m_deal.Time());
//+---------------------------------------------------------------------------------+
//| Returns true if a new bar has appeared for a symbol/period pair                 |
//+---------------------------------------------------------------------------------+
bool isNewBar(int SymbolLoop)
  {
//--- memorize the time of opening of the last bar in the static variable
   static datetime last_time=0;
//--- current time
   datetime lastbar_time=(datetime)SeriesInfoInteger(SymbolArray[SymbolLoop]+ suffix,Period(),SERIES_LASTBAR_DATE);

//--- if it is the first call of the function
   if(last_time==0)
     {
      //--- set the time and exit
      last_time=lastbar_time;
      return(false);
     }

//--- if the time differs
   if(last_time!=lastbar_time)
     {
      //--- memorize the time and return true
      last_time=lastbar_time;
      return(true);
     }
//--- if we passed to this line, then the bar is not new; return false
   return(false);
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|TimeDif                                                           |
//+------------------------------------------------------------------+
bool TimeDif()
  {
   long dif=0;
   bool NewBarCheck=true;
   HistorySelect(0,TimeCurrent());
   for(int i=HistoryDealsTotal()-1; i>=0; i--)
      if(m_deal.SelectByIndex(i)) // selects the deal by index for further access to its properties
        {
         dif=(long)TimeCurrent()-m_deal.Time();

         if(dif>timediff)
            break;
         else
            if(m_deal.Symbol()==m_symbol.Name() && m_deal.Magic()==m_magic)

               NewBarCheck=false;
        }

   return(NewBarCheck);
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| CheckSignal                                                      |
//+------------------------------------------------------------------+
void CheckSignal(int SymbolLoop, bool &buy_signal,bool &sell_signal)
  {
   buy_signal =false;
   sell_signal=false;

   bool rsi_buy  = false;
   bool rsi_sell = false;

   bool MA_buy   = true;
   bool MA_sell  = true;

   bool good_buy  = false;
   bool good_sell = false;

//TuningStrategy(); // signa cstm sym


   if(!MaxPairsWithOpenPositions())
     {
      return;
     }

   if(CheckTimesForTrade)
      if(!TimeCheck())
        {
         return;
        }

   if(InpTradeAfterDif)
      if(!TimeDif())
        {
         return;
        }

   if(InpTradeOnNewBar)
      if(!isNewBar(SymbolLoop))
        {
         return;
        }

   if(InpUseSpreadFilter)
      if(!SpreadExceeded(SymbolLoop))
        {
         return;
        }

   if(!CheckTime()) // back test loss filtering ???
     {
      return;
     }

   if(Inp_RSI_Use)
     {
      CheckRSISignal(SymbolLoop,rsi_buy,rsi_sell);
     }

   if(Inp_MA_Use)
     {
      CheckMASignal(SymbolLoop,MA_buy,MA_sell);
     }

   if(InpBuyTrades)
      good_buy  =  rsi_buy  && MA_buy ;

   if(InpSellTrades)
      good_sell =  rsi_sell && MA_sell;

   if(good_sell)
     {
      sell_signal = true;
     }

   if(good_buy)
     {
      buy_signal = true;
     }

  }

//+------------------------------------------------------------------+
//| Check RSI Signal                                                 |
//+------------------------------------------------------------------+
void CheckRSISignal(int SymbolLoop,bool &rsi_buy,bool &rsi_sell)
  {
   rsi_buy  = false;
   rsi_sell = false;

   double rsi[];
   ArraySetAsSeries(rsi,true);

   int start_pos=0,count=5;

   if(!iGetArray(handle_iRSI[SymbolLoop],0,start_pos,count,rsi))
     {
      return;
     }

   if(rsi[ArrayMaximum(rsi)]>Inp_RSI_Up_Level)
     {
      rsi_buy = false;
      rsi_sell = true;
     }

   if(rsi[ArrayMinimum(rsi)]<Inp_RSI_Down_Level)
     {
      rsi_buy  = true;
      rsi_sell = false;
     }
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Check MA Signal                                                  |
//+------------------------------------------------------------------+
void CheckMASignal(int SymbolLoop,bool &MA_buy,bool &MA_sell)
  {
   MA_buy  = false;
   MA_sell = false;

   double sMA[];
   ArraySetAsSeries(sMA,true);
   double bMA[];
   ArraySetAsSeries(bMA,true);

   int start_pos=0,count=3;

   if(!iGetArray(handle_iBMA[SymbolLoop],0,start_pos,count,bMA)||!iGetArray(handle_iSMA[SymbolLoop],0,start_pos,count,sMA))
     {
      return;
     }


   if((bMA[1] > sMA[1])&& (bMA[0] < sMA[0]))

      MA_buy  = true;

   if((bMA[1] < sMA[1])&& (bMA[0] > sMA[0]))

      MA_sell = true;

  }
//+------------------------------------------------------------------+
//| Get value of buffers                                             |
//+------------------------------------------------------------------+
double iGetArray(const int handle,const int buffer,const int start_pos,const int count,double &arr_buffer[])
  {
   bool result=true;
   if(!ArrayIsDynamic(arr_buffer))
     {
      Print("This a no dynamic array!");
      return(false);
     }
   ArrayFree(arr_buffer); // ???
//--- reset error code
   ResetLastError();
//--- fill a part of the iBands array with values from the indicator buffer
   int copied=CopyBuffer(handle,buffer,start_pos,count,arr_buffer);
   if(copied!=count)
     {
      //--- if the copying fails, tell the error code
      PrintFormat("Failed to copy data from the indicator, error code %d",GetLastError());
      //--- quit with zero result - it means that the indicator is considered as not calculated
      return(false);
     }
   return(result);
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void ResizeIndicatorHandleArrays()
  {
//Indicator Handles
   ArrayResize(handle_iRSI, NumberOfTradeableSymbols);
   ArrayResize(handle_iBMA, NumberOfTradeableSymbols);
   ArrayResize(handle_iSMA, NumberOfTradeableSymbols);

   ArrayResize(handle_iDBMA, NumberOfTradeableSymbols);
   ArrayResize(handle_iDSMA, NumberOfTradeableSymbols);
   ArrayResize(handle_iStochastic, NumberOfTradeableSymbols);
   ArrayResize(handle_iBollinger, NumberOfTradeableSymbols);

//Add other indicators here as required by your EA
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
//SET UP REQUIRED INDICATOR HANDLES (arrays because of multi-symbol capability in EA) // generate main & recovery signal
bool SetUpIndicatorHandles()
  {
//Bollinger Bands
   for(int SymbolLoop=0; SymbolLoop < NumberOfTradeableSymbols; SymbolLoop++)
     {
      //Reset any previous error codes so that only gets set if problem setting up indicator handle
      ResetLastError();


      if(Inp_RSI_Use)
        {
         handle_iRSI[SymbolLoop]=iRSI(SymbolArray[SymbolLoop]+ suffix,Inp_RSI_TimeFrame,Inp_RSI_ma_period,Inp_RSI_applied_price);
         if(handle_iRSI[SymbolLoop]==INVALID_HANDLE)
           {
            PrintFormat("Failed to create handle of the iRSI 1 indicator for the symbol %s/%s, error code %d",
                        SymbolArray[SymbolLoop]+ suffix,
                        EnumToString(Inp_RSI_TimeFrame),
                        GetLastError());
            return false;
           }
        }

      if(Inp_MA_Use)
        {
         handle_iBMA[SymbolLoop]=iMA(SymbolArray[SymbolLoop]+ suffix,Inp_MA_TimeFrame,BMA,0,Inp_MA_METHOD, Inp_MA_applied_price);
         if(handle_iBMA[SymbolLoop]==INVALID_HANDLE)
           {
            PrintFormat("Failed to create handle of the iBMA 1 indicator for the symbol %s/%s, error code %d",
                        SymbolArray[SymbolLoop]+ suffix,
                        EnumToString(Inp_MA_TimeFrame),
                        GetLastError());
            return false;
           }
         handle_iSMA[SymbolLoop]=iMA(SymbolArray[SymbolLoop]+ suffix,Inp_MA_TimeFrame,SMA,0,Inp_MA_METHOD, Inp_MA_applied_price);
         if(handle_iSMA[SymbolLoop]==INVALID_HANDLE)
           {
            PrintFormat("Failed to create handle of the iSMA 1 indicator for the symbol %s/%s, error code %d",
                        SymbolArray[SymbolLoop]+ suffix,
                        EnumToString(Inp_MA_TimeFrame),
                        GetLastError());
            return false;
           }
        }
      if(InpRecovery)
         if(InpUseDynamicLevelsForRecovery)
           {
            if(InpUseEmaForDynamicRecoveryLevels)
              {
               handle_iDBMA[SymbolLoop]=iMA(SymbolArray[SymbolLoop]+ suffix,Inp_DMA_TimeFrame,DBMA,0,Inp_DMA_METHOD, Inp_DMA_applied_price);
               if(handle_iDBMA[SymbolLoop]==INVALID_HANDLE)
                 {
                  PrintFormat("Failed to create handle of the iDBMA 1 indicator for the symbol %s/%s, error code %d",
                              SymbolArray[SymbolLoop]+ suffix,
                              EnumToString(Inp_DMA_TimeFrame),
                              GetLastError());
                  return false;
                 }
               handle_iDSMA[SymbolLoop]=iMA(SymbolArray[SymbolLoop]+ suffix,Inp_DMA_TimeFrame,DSMA,0,Inp_DMA_METHOD, Inp_DMA_applied_price);
               if(handle_iDSMA[SymbolLoop]==INVALID_HANDLE)
                 {
                  PrintFormat("Failed to create handle of the iDSMA 1 indicator for the symbol %s/%s, error code %d",
                              SymbolArray[SymbolLoop]+ suffix,
                              EnumToString(Inp_DMA_TimeFrame),
                              GetLastError());
                  return false;
                 }
              }

            if(InpUseStochForDynamicRecoveryLevels)
              {
               handle_iStochastic[SymbolLoop]=iStochastic(SymbolArray[SymbolLoop]+suffix,Inp_Stoch_TimeFrame,Inp_Stoch_KPeriod,Inp_Stoch_dPeriod,Inp_Stoch_Slowing,Inp_Stoch_MA_METHOD,Inp_Stoch_price_field);
               if(handle_iStochastic[SymbolLoop]==INVALID_HANDLE)
                 {
                  PrintFormat("Failed to create handle of the iStoch indicator for the symbol %s/%s, error code %d",
                              SymbolArray[SymbolLoop],
                              EnumToString(Inp_Stoch_TimeFrame),
                              GetLastError());
                  return false;
                 }
              }//InpUseStochForDynamicRecoveryLevels
            if(InpUseBolingerForDynamicRecoveryLevels)

              {
               handle_iBollinger[SymbolLoop]=iBands(SymbolArray[SymbolLoop]+suffix,Inp_Bollinger_TimeFrame,Inp_Bollinger_Ma_Period,Inp_Bollinger_ma_shift,Inp_Bollinger_Deviation,Inp_Bollinger_applied_price);
               if(handle_iBollinger[SymbolLoop]==INVALID_HANDLE)
                 {
                  PrintFormat("Failed to create handle of the iBands indicator for the symbol %s/%s, error code %d",
                              SymbolArray[SymbolLoop],
                              EnumToString(Inp_Bollinger_TimeFrame),
                              GetLastError());
                  return false;
                 }
              }//InpUseBolingerForDynamicRecoveryLevels
           }//InpUseDynamicLevelsForRecovery
     }//for(int SymbolLoop=0; SymbolLoop
//All completed without errors so return true
   return true;
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Open position                                                    |
//+------------------------------------------------------------------+
void OpenPosition(const ENUM_POSITION_TYPE pos_type,const double level)
  {
   int count_buys=0;
   double volume_buys=0.0;
   double volume_biggest_buys=0.0;
   int count_sells=0;
   double volume_sells=0.0;
   double volume_biggest_sells=0.0;

   CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,count_sells,volume_sells,volume_biggest_sells);


   if(InpLotOrRisk==Auto)
     {
      double Equ_Balance = AccountInfoDouble(ACCOUNT_EQUITY)-GlobalVariableGet("OldBalance");;
      double devide = Equ_Balance/InpVolumeLotOrRisk;
      double devise = devide/100;
      if(Equ_Balance > 0)
         Long_Short_Lot = InpStartLot + NormalizeDouble(devise,2);
      else
         Long_Short_Lot = InpStartLot;
     }
   else
      if(InpLotOrRisk==Risk) // ??? free margine ? internet copy
        {
         if(m_money!=NULL)
            delete m_money;
         m_money=new CMoneyFixedMargin;
         if(m_money!=NULL)
           {
            if(!m_money.Init(GetPointer(m_symbol),Period(),m_adjusted_point))
               return;
            m_money.Percent(InpVolumeLotOrRisk);
           }
         else
           {
            Print(__FUNCTION__,", ERROR: Object CMoneyFixedMargin is NULL");
            return;
           }
        }

//--- buy
   if(pos_type==POSITION_TYPE_BUY)

      if(!AvoidTradingSameCurrencies || ((AvoidTradingSameCurrencies) && CorrelationDirect(POSITION_TYPE_BUY) && CorrelationOpposite(POSITION_TYPE_SELL)))

         if(count_buys < 1) // validation , all "level" are for validation check - diff broker diff min slTp & step level
           {
            double sl=(InpStopLoss==0)?0.0:m_symbol.Bid()-ExtStopLoss;
            if(sl!=0.0 && ExtStopLoss<level)   // check sl
               sl=m_symbol.Bid()-level;

            double tp=(InpTakeProfit==0)?0.0:m_symbol.Ask()+ExtTakeProfit;
            if(tp!=0.0 && ExtTakeProfit<level) // check tp
               tp=m_symbol.Ask()+level;

            OpenBuy(sl,tp);
           }
//--- sell
   if(pos_type==POSITION_TYPE_SELL)

      if(!AvoidTradingSameCurrencies || ((AvoidTradingSameCurrencies) && CorrelationDirect(POSITION_TYPE_SELL) && CorrelationOpposite(POSITION_TYPE_BUY)))

         if(count_sells < 1) // validation , all "level" are for validation check - diff broker diff min slTp & step level
           {
            double sl=(InpStopLoss==0)?0.0:m_symbol.Ask()+ExtStopLoss;
            if(sl!=0.0 && ExtStopLoss<level)   // check sl
               sl=m_symbol.Ask()+level;

            double tp=(InpTakeProfit==0)?0.0:m_symbol.Bid()-ExtTakeProfit;
            if(tp!=0.0 && ExtTakeProfit<level) // check tp
               tp=m_symbol.Bid()-level;

            OpenSell(sl,tp);
           }
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Check the correctness of the position volume                     |
//+------------------------------------------------------------------+ // validation diff brkr diff min/max/step for volume
bool CheckVolumeValue(double volume,string &error_description)
  {
//--- minimal allowed volume for trade operations
   double min_volume=m_symbol.LotsMin();
   if(volume<min_volume)
     {
      error_description=StringFormat("Volume is less than the minimal allowed SYMBOL_VOLUME_MIN=%.2f",min_volume);
      return(false);
     }
//--- maximal allowed volume of trade operations
   double max_volume=m_symbol.LotsMax();
   if(volume>max_volume)
     {
      error_description=StringFormat("Volume is greater than the maximal allowed SYMBOL_VOLUME_MAX=%.2f",max_volume);
      return(false);
     }
//--- get minimal step of volume changing
   double volume_step=m_symbol.LotsStep();
   int ratio=(int)MathRound(volume/volume_step);
   if(MathAbs(ratio*volume_step-volume)>0.0000001)
     {
      error_description=StringFormat("Volume is not a multiple of the minimal step SYMBOL_VOLUME_STEP=%.2f, the closest correct volume is %.2f",
                                     volume_step,ratio*volume_step);
      return(false);
     }
   error_description="Correct volume value";
   return(true);
  }
//+------------------------------------------------------------------+
// Normalizes the lot size for the trade
//+------------------------------------------------------------------+ // ??? interfier wite our volume setting? internet download ? backtest chek
double NormalizeVolume(double pVolume)
  {
   double volume  = 0;
   double volMin = SymbolInfoDouble(m_symbol.Name(), SYMBOL_VOLUME_MIN);
   double volMax = SymbolInfoDouble(m_symbol.Name(), SYMBOL_VOLUME_MAX);
   double volStp = SymbolInfoDouble(m_symbol.Name(), SYMBOL_VOLUME_STEP);

   volume = MathMax(volMin, pVolume);
   volume = MathMin(volMax, volume);

   volume = MathRound(volume / volStp) * volStp;


   return (volume);
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Check Freeze and Stops levels                                    |
//+------------------------------------------------------------------+ // validation ??? what dose it do? https://www.mql5.com/en/articles/2555
bool FreezeStopsLevels(double &level)
  {
   if(!RefreshRates() || !m_symbol.Refresh())
      return(false);
//--- FreezeLevel -> for pending order and modification
   double freeze_level=m_symbol.FreezeLevel()*m_symbol.Point();
   if(freeze_level==0.0)
      freeze_level=(m_symbol.Ask()-m_symbol.Bid())*3.0;
   freeze_level*=1.1;
//--- StopsLevel -> for TakeProfit and StopLoss
   double stop_level=m_symbol.StopsLevel()*m_symbol.Point();
   if(stop_level==0.0)
      stop_level=(m_symbol.Ask()-m_symbol.Bid())*3.0;
   stop_level*=1.1;

   if(freeze_level<=0.0 || stop_level<=0.0)
      return(false);

   level=(freeze_level>stop_level)?freeze_level:stop_level;
//---
   return(true);
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Open Buy position                                                |
//+------------------------------------------------------------------+
void OpenBuy(double sl,double tp)
  {
   sl=m_symbol.NormalizePrice(sl);
   tp=m_symbol.NormalizePrice(tp);

   double long_lot=0.0,Long_lot=0.0;

//+------------------------------------------------------------------+ lotSize check
   if(InpLotOrRisk==Risk)
     {
      long_lot=m_money.CheckOpenLong(m_symbol.Ask(),sl);
      if(InpPrintLog)
        {
         Print("sl=",DoubleToString(sl,m_symbol.Digits()),
               ", CheckOpenLong: ",DoubleToString(long_lot,2),
               ", Balance: ",    DoubleToString(m_account.Balance(),2),
               ", Equity: ",     DoubleToString(m_account.Equity(),2),
               ", FreeMargin: ", DoubleToString(m_account.FreeMargin(),2));
        }
      if(long_lot==0.0)
        {
         if(InpPrintLog)
            Print(__FUNCTION__,", ERROR: method CheckOpenLong returned the value of \"0.0\"");
         return;
        }
     }
   else
      if(InpLotOrRisk==Auto)
        {
         long_lot=Long_Short_Lot;
        }
      else
        {
         long_lot=InpVolumeLotOrRisk; // fix lot
        }
   if(long_lot>InpMaxLot)
      long_lot = InpMaxLot;
   Long_lot= long_lot;

   string err_text="";
   if(!CheckVolumeValue(Long_lot,err_text)) // ------------------------------------------------validation
     {
      //--- when testing, we will only output to the log about incorrect input parameters
      if(MQLInfoInteger(MQL_TESTER))
        {
         Print(__FUNCTION__,", ERROR: ",err_text);

        }
      else // if the Expert Advisor is run on the chart, tell the user about the error
        {
         Alert(__FUNCTION__,", ERROR: ",err_text);

        }
      return;
     }


   if(m_symbol.LotsLimit()>0.0)
     {
      int count_buys=0;
      double volume_buys=0.0;
      double volume_biggest_buys=0.0;
      int count_sells=0;
      double volume_sells=0.0;
      double volume_biggest_sells=0.0;
      CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,
                            count_sells,volume_sells,volume_biggest_sells);
      if(volume_buys+volume_sells+Long_lot>m_symbol.LotsLimit())
        {
         Print("#0 Buy, Volume Buy (",DoubleToString(volume_buys,2),
               ") + Volume Sell (",DoubleToString(volume_sells,2),
               ") + Volume long (",DoubleToString(Long_lot,2),
               ") > Lots Limit (",DoubleToString(m_symbol.LotsLimit(),2),")");
         return;
        }
     }
//--- check volume before OrderSend to avoid "not enough money" error (CTrade)
   double free_margin_check= m_account.FreeMarginCheck(m_symbol.Name(),ORDER_TYPE_BUY,Long_lot,m_symbol.Ask()); // validation

   if(free_margin_check>0)
     {
      if(m_trade.Buy(Long_lot,m_symbol.Name(),m_symbol.Ask(),sl,tp,InpComment)) // CTrade::Buy -> "true"
        {
         if(m_trade.ResultDeal()==0)
           {
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+ important

            if(InpPrintLog)
               Print("#1 Buy -> false. Result Retcode: ",m_trade.ResultRetcode(),
                     ", description of result: ",m_trade.ResultRetcodeDescription());
            if(InpPrintLog)
               PrintResultTrade(m_trade,m_symbol);
           }
         else
           {
            if(InpPrintLog)
               Print("#2 Buy -> true. Result Retcode: ",m_trade.ResultRetcode(),
                     ", description of result: ",m_trade.ResultRetcodeDescription());
            if(InpPrintLog)
               PrintResultTrade(m_trade,m_symbol);
           }
        }
      else
        {
         if(InpPrintLog)
            Print("#3 Buy -> false. Result Retcode: ",m_trade.ResultRetcode(),
                  ", description of result: ",m_trade.ResultRetcodeDescription());
         if(InpPrintLog)
            PrintResultTrade(m_trade,m_symbol);
        }
     }
   else
     {
      if(InpPrintLog)
         Print(__FUNCTION__,", ERROR: method CAccountInfo::FreeMarginCheck returned the value ",DoubleToString(free_margin_check,2));
      return;
     }
//---
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Open Sell position                                               |
//+------------------------------------------------------------------+
void OpenSell(double sl,double tp)
  {
   sl=m_symbol.NormalizePrice(sl);
   tp=m_symbol.NormalizePrice(tp);

   double short_lot=0.0,Short_lot=0.0;
   if(InpLotOrRisk==Risk)
     {
      short_lot=m_money.CheckOpenShort(m_symbol.Bid(),sl);
      if(InpPrintLog)
        {
         Print("sl=",DoubleToString(sl,m_symbol.Digits()),
               ", CheckOpenLong: ",DoubleToString(short_lot,2),
               ", Balance: ",    DoubleToString(m_account.Balance(),2),
               ", Equity: ",     DoubleToString(m_account.Equity(),2),
               ", FreeMargin: ", DoubleToString(m_account.FreeMargin(),2));
        }
      if(short_lot==0.0)
        {
         if(InpPrintLog)
            Print(__FUNCTION__,", ERROR: method CheckOpenShort returned the value of \"0.0\"");
         return;
        }
     }
   else
      if(InpLotOrRisk==Auto)
        {
         short_lot=Long_Short_Lot;
        }
      else
        {
         short_lot=InpVolumeLotOrRisk;
        }
   if(short_lot>InpMaxLot)
      short_lot = InpMaxLot;
   Short_lot=short_lot;

   string err_text="";
   if(!CheckVolumeValue(Short_lot,err_text))
     {
      //--- when testing, we will only output to the log about incorrect input parameters
      if(MQLInfoInteger(MQL_TESTER))
        {
         Print(__FUNCTION__,", ERROR: ",err_text);

        }
      else // if the Expert Advisor is run on the chart, tell the user about the error
        {
         Alert(__FUNCTION__,", ERROR: ",err_text);

        }
      return;
     }

   if(m_symbol.LotsLimit()>0.0)
     {
      int count_buys=0;
      double volume_buys=0.0;
      double volume_biggest_buys=0.0;
      int count_sells=0;
      double volume_sells=0.0;
      double volume_biggest_sells=0.0;
      CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,
                            count_sells,volume_sells,volume_biggest_sells);
      if(volume_buys+volume_sells+Short_lot>m_symbol.LotsLimit())
        {
         Print("#0 Buy, Volume Buy (",DoubleToString(volume_buys,2),
               ") + Volume Sell (",DoubleToString(volume_sells,2),
               ") + Volume short (",DoubleToString(Short_lot,2),
               ") > Lots Limit (",DoubleToString(m_symbol.LotsLimit(),2),")");
         return;
        }
     }
//--- check volume before OrderSend to avoid "not enough money" error (CTrade)
   double free_margin_check= m_account.FreeMarginCheck(m_symbol.Name(),ORDER_TYPE_SELL,Short_lot,m_symbol.Bid());

   if(free_margin_check>0)
     {
      if(m_trade.Sell(Short_lot,m_symbol.Name(),m_symbol.Bid(),sl,tp,InpComment)) // CTrade::Sell -> "true"
        {
         if(m_trade.ResultDeal()==0)
           {
            if(InpPrintLog)
               Print("#1 Sell -> false. Result Retcode: ",m_trade.ResultRetcode(),
                     ", description of result: ",m_trade.ResultRetcodeDescription());
            if(InpPrintLog)
               PrintResultTrade(m_trade,m_symbol);
           }
         else
           {
            if(InpPrintLog)
               Print("#2 Sell -> true. Result Retcode: ",m_trade.ResultRetcode(),
                     ", description of result: ",m_trade.ResultRetcodeDescription());
            if(InpPrintLog)
               PrintResultTrade(m_trade,m_symbol);
           }
        }
      else
        {

         if(InpPrintLog)
            Print("#3 Sell -> false. Result Retcode: ",m_trade.ResultRetcode(),
                  ", description of result: ",m_trade.ResultRetcodeDescription());
         if(InpPrintLog)
            PrintResultTrade(m_trade,m_symbol);
        }
     }
   else
     {
      if(InpPrintLog)
         Print(__FUNCTION__,", ERROR: method CAccountInfo::FreeMarginCheck returned the value ",DoubleToString(free_margin_check,2));
      return;
     }
//---
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Print CTrade result                                              |
//+------------------------------------------------------------------+
void PrintResultTrade(CTrade &trade,CSymbolInfo &symbol)
  {
   Print("File: ",__FILE__,", symbol: ",symbol.Name());
   Print("Code of request result: "+IntegerToString(trade.ResultRetcode()));
   Print("code of request result as a string: "+trade.ResultRetcodeDescription());
   Print("Deal ticket: "+IntegerToString(trade.ResultDeal()));
   Print("Order ticket: "+IntegerToString(trade.ResultOrder()));
   Print("Volume of deal or order: "+DoubleToString(trade.ResultVolume(),2));
   Print("Price, confirmed by broker: "+DoubleToString(trade.ResultPrice(),symbol.Digits()));
   Print("Current bid price: "+DoubleToString(symbol.Bid(),symbol.Digits())+" (the requote): "+DoubleToString(trade.ResultBid(),symbol.Digits()));
   Print("Current ask price: "+DoubleToString(symbol.Ask(),symbol.Digits())+" (the requote): "+DoubleToString(trade.ResultAsk(),symbol.Digits()));
   Print("Broker comment: "+trade.ResultComment());
   int d=0;
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Calculate all positions                                          |
//+------------------------------------------------------------------+
void CalculateAllPositions(int &count_buys,double &volume_buys,double &volume_biggest_buys,
                           int &count_sells,double &volume_sells,double &volume_biggest_sells)
  {
   count_buys  =0;
   volume_buys   = 0.0;
   volume_biggest_buys  = 0.0;
   count_sells =0;
   volume_sells  = 0.0;
   volume_biggest_sells = 0.0;
   for(int i=PositionsTotal()-1; i>=0; i--)
      if(m_position.SelectByIndex(i)) // selects the position by index for further access to its properties
         if(m_position.Symbol()==m_symbol.Name() && m_position.Magic()==m_magic)
           {
            if(m_position.PositionType()==POSITION_TYPE_BUY)
              {
               count_buys++;
               volume_buys+=m_position.Volume();
               if(m_position.Volume()>volume_biggest_buys)
                  volume_biggest_buys=m_position.Volume();
               continue;
              }
            else
               if(m_position.PositionType()==POSITION_TYPE_SELL)
                 {
                  count_sells++;
                  volume_sells+=m_position.Volume();
                  if(m_position.Volume()>volume_biggest_sells)
                     volume_biggest_sells=m_position.Volume();
                 }
           }
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Trailing                                                         |
//+------------------------------------------------------------------+  // NormalTrailing only
void NormalTrailing()
  {
   int count_buys=0;
   double volume_buys=0.0;
   double volume_biggest_buys=0.0;
   int count_sells=0;
   double volume_sells=0.0;
   double volume_biggest_sells=0.0;
   CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,count_sells,volume_sells,volume_biggest_sells);
   if(InpTrailingStop==0)
      return;

   for(int i=0 ; i<=PositionsTotal()-1 ; i++) // returns the number of open positions
      if(m_position.SelectByIndex(i))
         if(m_position.Symbol()==m_symbol.Name() && m_position.Magic()==m_magic)
           {
            if(m_position.PositionType()==POSITION_TYPE_BUY)
              {
               if(count_buys==1)

                  if(m_symbol.Bid()-m_position.PriceOpen()>ExtMinProfitTrailingStop)

                     if(m_symbol.Bid()-m_position.PriceOpen()>ExtTrailingStop+ExtTrailingStep)

                        if(m_position.StopLoss()<m_symbol.Bid()-(ExtTrailingStop+ExtTrailingStep) || (m_position.StopLoss()==0))

                           if((m_position.TakeProfit()-m_symbol.Ask())>(m_symbol.FreezeLevel()*m_symbol.Point())
                              && (m_position.TakeProfit()-m_symbol.Ask())>(m_symbol.StopsLevel()*m_symbol.Point())
                              && ExtTrailingStop>((m_symbol.StopsLevel()+2)*m_symbol.Point())
                              && ExtTrailingStop>((m_symbol.FreezeLevel()+2)*m_symbol.Point()))

                              if(!m_trade.PositionModify(m_position.Ticket(),m_symbol.NormalizePrice(m_symbol.Bid()-ExtTrailingStop),m_position.TakeProfit()))

                                 Print("Modify BUY ",m_position.Ticket()," Position -> false. Result Retcode: ",m_trade.ResultRetcode(),", description of result: ",m_trade.ResultRetcodeDescription());
              }
            else
               if(m_position.PositionType()==POSITION_TYPE_SELL)
                 {
                  if(count_sells==1)

                     if(m_position.PriceOpen()-m_symbol.Ask()>ExtMinProfitTrailingStop)

                        if(m_position.PriceOpen()-m_symbol.Ask()>ExtTrailingStop+ExtTrailingStep)

                           if((m_position.StopLoss()>(m_symbol.Ask()+(ExtTrailingStop+ExtTrailingStep))) || (m_position.StopLoss()==0))

                              if((m_symbol.Bid()-m_position.TakeProfit())>(m_symbol.FreezeLevel()*m_symbol.Point())
                                 && (m_symbol.Bid()-m_position.TakeProfit())>(m_symbol.FreezeLevel()*m_symbol.Point())
                                 && ExtTrailingStop>((m_symbol.StopsLevel()+2)*m_symbol.Point())
                                 && ExtTrailingStop>((m_symbol.FreezeLevel()+2)*m_symbol.Point()))

                                 if(!m_trade.PositionModify(m_position.Ticket(),m_symbol.NormalizePrice(m_symbol.Ask()+ExtTrailingStop),m_position.TakeProfit()))

                                    Print("Modify SELL ",m_position.Ticket()," Position -> false. Result Retcode: ",m_trade.ResultRetcode(),", description of result: ",m_trade.ResultRetcodeDescription());
                 }

           }
  }
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Check Recovery Signal                                            |
//+------------------------------------------------------------------+ // only generate rec sig
void CheckRecoverySignal(int SymbolLoop, bool &Recoverybuy_signal,bool &Recoverysell_signal)
  {
   Recoverybuy_signal  =false;
   Recoverysell_signal =false;

   bool DMA_buy   = false;
   bool DMA_sell  = false;

   bool Stoch_buy  =false;
   bool Stoch_sell =false;

   bool bollinger_buyRecovery  =false;
   bool bollinger_sellRecovery =false;

   if(CalclateAllowBuyRecovery()) // in recovery zone + recovery pos
     {
      CheckDMASignal(SymbolLoop,DMA_buy,DMA_sell);
      CheckStochSignal(SymbolLoop,Stoch_buy,Stoch_sell);
      CheckBollingerRecoverySignal(SymbolLoop,bollinger_buyRecovery,bollinger_sellRecovery);
      if(DMA_buy || Stoch_buy || bollinger_buyRecovery)
         Recoverybuy_signal = true;
     }

   if(CalclateAllowSellRecovery())
     {
      CheckDMASignal(SymbolLoop,DMA_buy,DMA_sell);
      CheckStochSignal(SymbolLoop,Stoch_buy,Stoch_sell);
      CheckBollingerRecoverySignal(SymbolLoop,bollinger_buyRecovery,bollinger_sellRecovery);
      if(DMA_sell || Stoch_sell || bollinger_sellRecovery)
         Recoverysell_signal = true;
     }
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| CalclateAllow Buy For Recovery                                   |
//+------------------------------------------------------------------+
bool CalclateAllowBuyRecovery()
  {
   bool signal =false;
   int count_buys=0;
   double volume_buys=0.0;
   double volume_biggest_buys=0.0;
   int count_sells=0;
   double volume_sells=0.0;
   double volume_biggest_sells=0.0;
   CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,count_sells,volume_sells,volume_biggest_sells);

   double OpenPrice[];

   if(count_buys>0)
     {
      ArrayResize(OpenPrice,count_buys);
     }

   short x=0;
   double FirstOpenPrice,LastOpenPrice,DistanceLoss=0;

   for(int i=PositionsTotal()-1; i>=0; i--)

      if(m_position.SelectByIndex(i)) // selects the position by index for further access to its properties

         if(m_position.Symbol()==m_symbol.Name() && m_position.Magic()==m_magic && m_position.PositionType()==POSITION_TYPE_BUY)

           {
            OpenPrice[x] = m_position.PriceOpen();
            x++;
           }

   if(InpRecoveryManagement==ONLY_ONE)
     {
      if(count_buys>0)
        {
         LastOpenPrice=OpenPrice[ArrayMinimum(OpenPrice)];
         DistanceLoss = LastOpenPrice-m_symbol.Ask();
         if((DistanceLoss>ExtRecoveryTradeDistance)&&(count_buys < (InpNumberOfRecoveryTrades + 1)))
            signal=true;
        }

     }
   else
     {
      if(count_buys>0)
        {
         FirstOpenPrice=OpenPrice[ArrayMaximum(OpenPrice)];
         DistanceLoss = FirstOpenPrice-m_symbol.Ask();
        }

      int Devide=0;
      if(ExtRecoveryTradeDistance>0)
         Devide =(int) MathFloor(DistanceLoss/ExtRecoveryTradeDistance);
      int Number = 0;
      if(Devide>=1)
         if(InpRecoveryManagement==PROPORTIONAL)
            Number= Devide + 1;
         else
            if(InpRecoveryManagement==MARTINGLE)
               Number=(int)MathPow(2,(Devide+1))-1;

      if(count_buys < Number && count_buys < InpNumberOfRecoveryTrades)
        {
         signal=true;
        }
     }

   return (signal);
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| CalclateAllow Sell For Recovery                                  |
//+------------------------------------------------------------------+
bool CalclateAllowSellRecovery()
  {
   bool signal =false;
   int count_buys=0;
   double volume_buys=0.0;
   double volume_biggest_buys=0.0;
   int count_sells=0;
   double volume_sells=0.0;
   double volume_biggest_sells=0.0;
   CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,count_sells,volume_sells,volume_biggest_sells);

   double OpenPrice[];

   if(count_sells>0)
     {
      ArrayResize(OpenPrice,count_sells);
     }
   short x=0;
   double FirstOpenPrice,LastOpenPrice,DistanceLoss=0;

   for(int i=PositionsTotal()-1; i>=0; i--)

      if(m_position.SelectByIndex(i)) // selects the position by index for further access to its properties

         if(m_position.Symbol()==m_symbol.Name() && m_position.Magic()==m_magic && m_position.PositionType()==POSITION_TYPE_SELL)

           {
            OpenPrice[x] = m_position.PriceOpen();
            x++;
           }

   if(InpRecoveryManagement==ONLY_ONE)
     {

      if(count_sells>0)
        {
         LastOpenPrice=OpenPrice[ArrayMaximum(OpenPrice)];
         DistanceLoss = m_symbol.Bid()-LastOpenPrice;
         if((DistanceLoss>ExtRecoveryTradeDistance)&&(count_sells < (InpNumberOfRecoveryTrades + 1)))
            signal=true;
        }
     }
   else
     {

      if(count_sells>0)
        {
         FirstOpenPrice=OpenPrice[ArrayMinimum(OpenPrice)];
         DistanceLoss = m_symbol.Bid()-FirstOpenPrice;
        }

      int Devide=0;
      if(ExtRecoveryTradeDistance>0)
         Devide =(int) MathFloor(DistanceLoss/ExtRecoveryTradeDistance);
      int Number = 0;
      if(Devide>=1)
         if(InpRecoveryManagement==PROPORTIONAL)
            Number= Devide + 1;
         else
            if(InpRecoveryManagement==MARTINGLE)
               Number=(int)MathPow(2,(Devide+1))-1;

      if(count_sells < Number && count_sells < InpNumberOfRecoveryTrades)
        {
         signal=true;
        }
     }

   return (signal);
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Check DMA Signal  For Recovery                                   |
//+------------------------------------------------------------------+
void CheckDMASignal(int SymbolLoop,bool &DMA_buy,bool &DMA_sell)
  {
   DMA_buy = false;
   DMA_sell = false;
   if(!InpUseDynamicLevelsForRecovery)
     {
      DMA_buy = true;
      DMA_sell = true;
     }
   else
      if(InpUseDynamicLevelsForRecovery && InpUseEmaForDynamicRecoveryLevels)
        {
         double DsMA[];
         ArraySetAsSeries(DsMA,true);
         double DbMA[];
         ArraySetAsSeries(DbMA,true);

         int start_pos=0,count=3;

         if(!iGetArray(handle_iDBMA[SymbolLoop],0,start_pos,count,DbMA)||!iGetArray(handle_iDSMA[SymbolLoop],0,start_pos,count,DsMA))
           {
            return;
           }


         if(DbMA[1] > DsMA[1] && DbMA[0] < DsMA[0])

            DMA_buy  = true;

         if(DbMA[1] < DsMA[1] && DbMA[0] > DsMA[0])

            DMA_sell = true;

        }
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Check Stochastic Signal  For Recovery                            |
//+------------------------------------------------------------------+
void CheckStochSignal(int SymbolLoop,bool &Stoch_buy,bool &Stoch_sell)
  {
   Stoch_buy  =false;
   Stoch_sell =false;
   if(!InpUseDynamicLevelsForRecovery)
     {
      Stoch_buy  = true;
      Stoch_sell = true;
     }
   else
      if(InpUseDynamicLevelsForRecovery && InpUseStochForDynamicRecoveryLevels)
        {
         double  Main[],Signal[];
         ArraySetAsSeries(Main,true);
         ArraySetAsSeries(Signal,true);

         int start_pos=0,count=5;

         if(!iGetArray(handle_iStochastic[SymbolLoop],0,start_pos,count,Main) ||
            !iGetArray(handle_iStochastic[SymbolLoop],1,start_pos,count,Signal))
           {
            return;
           }

         if(Main[ArrayMaximum(Main)]>Inp_Stoch_Upper_Level   && Main[0]<Inp_Stoch_Up_Level)
           {
            Stoch_sell =true;
           }

         if(Main[ArrayMinimum(Main)]<Inp_Stoch_Downer_Level && Main[0]>Inp_Stoch_Down_Level)
           {
            Stoch_buy =true;
           }
        }
  }
//+------------------------------------------------------------------+
//|Check Bollinger Signal for recovery                               |
//+------------------------------------------------------------------+
void CheckBollingerRecoverySignal(int SymbolLoop,bool &bollinger_buyRecovery,bool &bollinger_sellRecovery)
  {
   bollinger_buyRecovery  =false;
   bollinger_sellRecovery =false;

   if(!InpUseDynamicLevelsForRecovery)
     {
      bollinger_buyRecovery  = true;
      bollinger_sellRecovery = true;
     }
   else
      if(InpUseDynamicLevelsForRecovery && InpUseBolingerForDynamicRecoveryLevels)
        {

         MqlRates rates[];
         double bands_upper_array[],bands_lower_array[],bands_middle_array[];
         ArraySetAsSeries(rates,true);
         ArraySetAsSeries(bands_upper_array,true);
         ArraySetAsSeries(bands_lower_array,true);
         ArraySetAsSeries(bands_middle_array,true);

         int start_pos=0,count=3;

         if(!iGetArray(handle_iBollinger[SymbolLoop],UPPER_BAND,start_pos,count,bands_upper_array) ||
            !iGetArray(handle_iBollinger[SymbolLoop],LOWER_BAND,start_pos,count,bands_lower_array) ||
            !iGetArray(handle_iBollinger[SymbolLoop],BASE_LINE,start_pos,count,bands_middle_array) ||
            CopyRates(SymbolArray[SymbolLoop]+suffix,0,start_pos,count,rates) < count)
           {
            return;
           }

         if(rates[1].close > bands_upper_array[1])
            if(m_symbol.Ask()<bands_upper_array[0])
              {
               bollinger_sellRecovery =true;
              }
         if(rates[1].close < bands_lower_array[1])
            if(m_symbol.Bid()>bands_lower_array[0])
              {
               bollinger_buyRecovery =true;
              }
        }
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Open position Recovery                                           |
//+------------------------------------------------------------------+
void OpenPositionRecovery(const ENUM_POSITION_TYPE pos_type,const double level)
  {
   string err_text="";
   double volume=0;
   double sl=0;
   double tp=0;
   for(int i=PositionsTotal()-1; i>=0; i--)
      if(m_position.SelectByIndex(i)) // selects the position by index for further access to its properties
         if(m_position.Symbol()==m_symbol.Name() && m_position.Magic()==m_magic)
           {
            if(m_position.PositionType()==pos_type)
              {
               volume = m_position.Volume();
               sl     = m_position.StopLoss();
               tp     = m_position.TakeProfit();
              }
           }

//--- check the input parameter "Lots"

   if(!CheckVolumeValue(volume,err_text))
     {
      //--- when testing, we will only output to the log about incorrect input parameters
      if(MQLInfoInteger(MQL_TESTER))
        {
         Print(__FUNCTION__,", ERROR: ",err_text);
        }
      else // if the Expert Advisor is run on the chart, tell the user about the error
        {
         Alert(__FUNCTION__,", ERROR: ",err_text);
        }
      return;
     }
//--- buy
   if(pos_type==POSITION_TYPE_BUY)

      OpenBuyRecovery(volume,sl,tp);

//--- sell
   if(pos_type==POSITION_TYPE_SELL)

      OpenSellRecovery(volume,sl,tp);

  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Open Buy position Recovery                                       |
//+------------------------------------------------------------------+
void OpenBuyRecovery(double volume,double sl,double tp)
  {
   sl=m_symbol.NormalizePrice(sl);
   tp=m_symbol.NormalizePrice(tp);

   double long_lot=volume;
   if(m_symbol.LotsLimit()>0.0)
     {
      int count_buys=0;
      double volume_buys=0.0;
      double volume_biggest_buys=0.0;
      int count_sells=0;
      double volume_sells=0.0;
      double volume_biggest_sells=0.0;
      CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,
                            count_sells,volume_sells,volume_biggest_sells);
      if(volume_buys+volume_sells+long_lot>m_symbol.LotsLimit())
        {
         Print("#0 Buy, Volume Buy (",DoubleToString(volume_buys,2),
               ") + Volume Sell (",DoubleToString(volume_sells,2),
               ") + Volume long (",DoubleToString(long_lot,2),
               ") > Lots Limit (",DoubleToString(m_symbol.LotsLimit(),2),")");
         return;
        }
     }
//--- check volume before OrderSend to avoid "not enough money" error (CTrade)
   double free_margin_check= m_account.FreeMarginCheck(m_symbol.Name(),ORDER_TYPE_BUY,long_lot,m_symbol.Ask());

   if(free_margin_check>0)
     {
      if(m_trade.Buy(long_lot,m_symbol.Name(),m_symbol.Ask(),sl,tp,RecoveryTradesComment)) // CTrade::Buy -> "true"
        {
         if(m_trade.ResultDeal()==0)
           {

            if(InpPrintLog)
               Print("#1 Buy -> false. Result Retcode: ",m_trade.ResultRetcode(),
                     ", description of result: ",m_trade.ResultRetcodeDescription());
            if(InpPrintLog)
               PrintResultTrade(m_trade,m_symbol);
           }
         else
           {
            if(InpPrintLog)
               Print("#2 Buy -> true. Result Retcode: ",m_trade.ResultRetcode(),
                     ", description of result: ",m_trade.ResultRetcodeDescription());
            if(InpPrintLog)
               PrintResultTrade(m_trade,m_symbol);
           }
        }
      else
        {
         if(InpPrintLog)
            Print("#3 Buy -> false. Result Retcode: ",m_trade.ResultRetcode(),
                  ", description of result: ",m_trade.ResultRetcodeDescription());
         if(InpPrintLog)
            PrintResultTrade(m_trade,m_symbol);
        }
     }
   else
     {
      if(InpPrintLog)
         Print(__FUNCTION__,", ERROR: method CAccountInfo::FreeMarginCheck returned the value ",DoubleToString(free_margin_check,2));
      return;
     }
//---
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Open Sell position Recovery                                      |
//+------------------------------------------------------------------+
void OpenSellRecovery(double volume,double sl,double tp)
  {
   sl=m_symbol.NormalizePrice(sl);
   tp=m_symbol.NormalizePrice(tp);

   double short_lot=volume;
   if(m_symbol.LotsLimit()>0.0)
     {
      int count_buys=0;
      double volume_buys=0.0;
      double volume_biggest_buys=0.0;
      int count_sells=0;
      double volume_sells=0.0;
      double volume_biggest_sells=0.0;
      CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,
                            count_sells,volume_sells,volume_biggest_sells);
      if(volume_buys+volume_sells+short_lot>m_symbol.LotsLimit())
        {
         Print("#0 Buy, Volume Buy (",DoubleToString(volume_buys,2),
               ") + Volume Sell (",DoubleToString(volume_sells,2),
               ") + Volume short (",DoubleToString(short_lot,2),
               ") > Lots Limit (",DoubleToString(m_symbol.LotsLimit(),2),")");
         return;
        }
     }
//--- check volume before OrderSend to avoid "not enough money" error (CTrade)
   double free_margin_check= m_account.FreeMarginCheck(m_symbol.Name(),ORDER_TYPE_SELL,short_lot,m_symbol.Bid());

   if(free_margin_check>0)
     {
      if(m_trade.Sell(short_lot,m_symbol.Name(),m_symbol.Bid(),sl,tp,RecoveryTradesComment)) // CTrade::Sell -> "true"
        {
         if(m_trade.ResultDeal()==0)
           {
            if(InpPrintLog)
               Print("#1 Sell -> false. Result Retcode: ",m_trade.ResultRetcode(),
                     ", description of result: ",m_trade.ResultRetcodeDescription());
            if(InpPrintLog)
               PrintResultTrade(m_trade,m_symbol);
           }
         else
           {
            if(InpPrintLog)
               Print("#2 Sell -> true. Result Retcode: ",m_trade.ResultRetcode(),
                     ", description of result: ",m_trade.ResultRetcodeDescription());
            if(InpPrintLog)
               PrintResultTrade(m_trade,m_symbol);
           }
        }
      else
        {

         if(InpPrintLog)
            Print("#3 Sell -> false. Result Retcode: ",m_trade.ResultRetcode(),
                  ", description of result: ",m_trade.ResultRetcodeDescription());
         if(InpPrintLog)
            PrintResultTrade(m_trade,m_symbol);
        }
     }
   else
     {
      if(InpPrintLog)
         Print(__FUNCTION__,", ERROR: method CAccountInfo::FreeMarginCheck returned the value ",DoubleToString(free_margin_check,2));
      return;
     }
//---
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| TrailingSLForRecovery                                            |
//+------------------------------------------------------------------+ // zero loss traling (mod n 2)
void TrailingSLForRecovery()
  {
   int PositionForThisCurrencyPair = 0;
   int count_buys=0;
   int count_sells=0;
   double volume_buys = 0;
   double SumOfWeight_buys = 0;
   double volume_sells = 0;
   double SumOfWeight_sells = 0;
   double OpenPrice_Buys  = 0;
   double OpenPrice_Sells = 0;
   for(int i=PositionsTotal()-1; i>=0; i--)
      if(m_position.SelectByIndex(i)) // selects the position by index for further access to its properties
         if(m_position.Symbol()==m_symbol.Name() && m_position.Magic()==m_magic)
           {
            PositionForThisCurrencyPair+=1;
            if(m_position.PositionType()==POSITION_TYPE_BUY)
              {
               count_buys+=1;
               volume_buys += m_position.Volume();
               SumOfWeight_buys += (m_position.Volume() * m_position.PriceOpen());
              }
            else
               if(m_position.PositionType()==POSITION_TYPE_SELL)
                 {
                  count_sells+=1;
                  volume_sells += m_position.Volume();
                  SumOfWeight_sells += (m_position.Volume() * m_position.PriceOpen());
                 }
           }
   if(volume_buys>0)
      OpenPrice_Buys  = m_symbol.NormalizePrice(SumOfWeight_buys /volume_buys)  ;

   if(volume_sells>0)
      OpenPrice_Sells = m_symbol.NormalizePrice(SumOfWeight_sells/volume_sells) ;

   if(InpRecoveryTrailingStop==0)
      return;

   for(int i=0 ; i<=PositionsTotal()-1 ; i++) // returns the number of open positions
      if(m_position.SelectByIndex(i))
         if(m_position.Symbol()==m_symbol.Name() && m_position.Magic()==m_magic)
           {
            if(m_position.PositionType()==POSITION_TYPE_BUY)
              {
               if(count_buys>InpNumberOfPosition)

                  if(m_symbol.Bid()-OpenPrice_Buys>ExtMinProfitRecoveryTrailingStop)

                     if(m_symbol.Bid()-OpenPrice_Buys>ExtRecoveryTrailingStop+ExtRecoveryTrailingStep)

                        if(m_position.StopLoss()<m_symbol.Bid()-(ExtRecoveryTrailingStop+ExtRecoveryTrailingStep))

                           if((m_position.TakeProfit()-m_symbol.Ask())>(m_symbol.FreezeLevel()*m_symbol.Point())
                              && (m_position.TakeProfit()-m_symbol.Ask())>(m_symbol.FreezeLevel()*m_symbol.Point())
                              && (ExtRecoveryTrailingStop>((m_symbol.StopsLevel()+2)*m_symbol.Point()))
                              && (ExtRecoveryTrailingStop>((m_symbol.FreezeLevel()+2)*m_symbol.Point())))

                              if(!m_trade.PositionModify(m_position.Ticket(),m_symbol.NormalizePrice(m_symbol.Bid()-ExtRecoveryTrailingStop),m_position.TakeProfit()))

                                 Print("Modify BUY ",m_position.Ticket()," Position -> false. Result Retcode: ",m_trade.ResultRetcode(),", description of result: ",m_trade.ResultRetcodeDescription());
              }

            else
               if(m_position.PositionType()==POSITION_TYPE_SELL)
                 {
                  if(count_sells>InpNumberOfPosition)

                     if(OpenPrice_Sells-m_symbol.Ask()>ExtMinProfitRecoveryTrailingStop)

                        if(OpenPrice_Sells-m_symbol.Ask()>ExtRecoveryTrailingStop+ExtRecoveryTrailingStep)

                           if((m_position.StopLoss()>(m_symbol.Ask()+(ExtRecoveryTrailingStop+ExtRecoveryTrailingStep))) ||(m_position.StopLoss()==0))

                              if((m_symbol.Bid()-m_position.TakeProfit())>(m_symbol.FreezeLevel()*m_symbol.Point())
                                 && (m_symbol.Bid()-m_position.TakeProfit())>(m_symbol.FreezeLevel()*m_symbol.Point())
                                 && (ExtRecoveryTrailingStop>((m_symbol.StopsLevel()+2)*m_symbol.Point()))
                                 && (ExtRecoveryTrailingStop>((m_symbol.FreezeLevel()+2)*m_symbol.Point())))

                                 if(!m_trade.PositionModify(m_position.Ticket(),m_symbol.NormalizePrice(m_symbol.Ask()+ExtRecoveryTrailingStop),m_position.TakeProfit()))

                                    Print("Modify SELL ",m_position.Ticket()," Position -> false. Result Retcode: ",m_trade.ResultRetcode(),", description of result: ",m_trade.ResultRetcodeDescription());

                 }
           }
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| TrailingSLForRecoveryFullwin                                     |
//+------------------------------------------------------------------+ // mode 3
void TrailingSLForRecoveryFullwin()
  {
   int count_buys=0;
   double volume_buys=0.0;
   double volume_biggest_buys=0.0;
   int count_sells=0;
   double volume_sells=0.0;
   double volume_biggest_sells=0.0;
   CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,count_sells,volume_sells,volume_biggest_sells);

   double OpenPricebuy[];
   double OpenPricesell[];
   if(count_buys>0)
     {
      ArrayResize(OpenPricebuy,count_buys);
     }
   if(count_sells>0)
     {
      ArrayResize(OpenPricesell,count_sells);
     }
   short x=0,z=0;
   double OpenPrice_Buys  = 0;
   double OpenPrice_Sells = 0;

   for(int i=PositionsTotal()-1; i>=0; i--)

      if(m_position.SelectByIndex(i)) // selects the position by index for further access to its properties

         if(m_position.Symbol()==m_symbol.Name() && m_position.Magic()==m_magic)
           {
            if(m_position.PositionType()==POSITION_TYPE_BUY)
              {
               OpenPricebuy[x] = m_position.PriceOpen();
               x++;
              }
            else
               if(m_position.PositionType()==POSITION_TYPE_SELL)
                 {
                  OpenPricesell[z] = m_position.PriceOpen();
                  z++;
                 }
           }


   if(count_buys>0)
      OpenPrice_Buys  = OpenPricebuy[ArrayMaximum(OpenPricebuy)];

   if(count_sells>0)
      OpenPrice_Sells = OpenPricesell[ArrayMinimum(OpenPricesell)]; ;

   if(InpRecoveryTrailingStop==0)
      return;

   for(int i=0 ; i<=PositionsTotal()-1 ; i++) // returns the number of open positions
      if(m_position.SelectByIndex(i))
         if(m_position.Symbol()==m_symbol.Name() && m_position.Magic()==m_magic)
           {
            if(m_position.PositionType()==POSITION_TYPE_BUY)
              {
               if(count_buys>1)

                  if(m_symbol.Bid()-OpenPrice_Buys>ExtMinProfitRecoveryTrailingStop)

                     if(m_symbol.Bid()-OpenPrice_Buys>ExtRecoveryTrailingStop+ExtRecoveryTrailingStep)

                        if(m_position.StopLoss()<m_symbol.Bid()-(ExtRecoveryTrailingStop+ExtRecoveryTrailingStep))

                           if((m_position.TakeProfit()-m_symbol.Ask())>(m_symbol.FreezeLevel()*m_symbol.Point())
                              && (m_position.TakeProfit()-m_symbol.Ask())>(m_symbol.FreezeLevel()*m_symbol.Point())
                              && (ExtRecoveryTrailingStop>((m_symbol.StopsLevel()+2)*m_symbol.Point()))
                              && (ExtRecoveryTrailingStop>((m_symbol.FreezeLevel()+2)*m_symbol.Point())))

                              if(!m_trade.PositionModify(m_position.Ticket(),m_symbol.NormalizePrice(m_symbol.Bid()-ExtRecoveryTrailingStop),m_position.TakeProfit()))

                                 Print("Modify BUY ",m_position.Ticket()," Position -> false. Result Retcode: ",m_trade.ResultRetcode(),", description of result: ",m_trade.ResultRetcodeDescription());
              }

            else
               if(m_position.PositionType()==POSITION_TYPE_SELL)
                 {
                  if(count_sells>1)

                     if(OpenPrice_Sells-m_symbol.Ask()>ExtMinProfitRecoveryTrailingStop)

                        if(OpenPrice_Sells-m_symbol.Ask()>ExtRecoveryTrailingStop+ExtRecoveryTrailingStep)

                           if((m_position.StopLoss()>(m_symbol.Ask()+(ExtRecoveryTrailingStop+ExtRecoveryTrailingStep))) ||(m_position.StopLoss()==0))

                              if((m_symbol.Bid()-m_position.TakeProfit())>(m_symbol.FreezeLevel()*m_symbol.Point())
                                 && (m_symbol.Bid()-m_position.TakeProfit())>(m_symbol.FreezeLevel()*m_symbol.Point())
                                 && (ExtRecoveryTrailingStop>((m_symbol.StopsLevel()+2)*m_symbol.Point()))
                                 && (ExtRecoveryTrailingStop>((m_symbol.FreezeLevel()+2)*m_symbol.Point())))

                                 if(!m_trade.PositionModify(m_position.Ticket(),m_symbol.NormalizePrice(m_symbol.Ask()+ExtRecoveryTrailingStop),m_position.TakeProfit()))

                                    Print("Modify SELL ",m_position.Ticket()," Position -> false. Result Retcode: ",m_trade.ResultRetcode(),", description of result: ",m_trade.ResultRetcodeDescription());

                 }
           }
  }
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//|Check time                                                        |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
bool CheckTime()
  {
   bool timecheck=true;
   datetime Time=TimeCurrent();
   if(((D'2022.03.10 00:00'<Time) && (Time<D'2022.03.23 00:00'))
      ||((D'2022.05.31 00:00'<Time) && (Time<D'2022.06.22 00:00'))
      ||((D'2021.02.17 00:00'<Time) && (Time<D'2021.02.25 00:00'))
     )
      if(tc==true)
         timecheck=false;

   return(timecheck);
  }

//+------------------------------------------------------------------+

//+------------------------------------------------------------------+

//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
