//+------------------------------------------------------------------+
//|                                                   MWRecovery.mq5 |
//|                                                      Mehdi Safar |
//|                  https://www.mql5.com/en/users/lzurawski1/seller |
//+------------------------------------------------------------------+
#property copyright "Mehdi Safar"
#property link      "https://www.mql5.com/en/users/lzurawski1/seller"
#property version   "1.00"
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
#include <Trade\PositionInfo.mqh>
#include <Trade\Trade.mqh>
#include <Trade\SymbolInfo.mqh>
#include <Trade\AccountInfo.mqh>

CPositionInfo  m_position;                   // trade position object
CTrade         m_trade;                      // trading object
CSymbolInfo    m_symbol;                     // symbol info object
CAccountInfo   m_account;                    // account info wrapper


enum ENUM_MARTINGLE_OR_PRPORTIONAL
  {
   PROPORTIONAL,  // PROPORTIONAL
   MARTINGLE      // MARTINGLE
  };

input bool     InpPrintLog           = true;                        // Print log
input ulong    m_slippage            = 10;                          // slippage
input group  "Recovery trades Mode";
bool     InpRecovery                   = true;                // Recovery Mode
input ushort   InpSLIfUsingRecovery          = 5500;                // Stop Loss If Using Recovery mode for all trade from first trade(in points)
input ushort   InpNumberOfRecoveryTrades     = 62;                  // Maximum Number Of Recovery Trades
input ushort   InpRecoveryTradeDistance      = 500;                 // Recovery Trades Distance(in points)
ENUM_MARTINGLE_OR_PRPORTIONAL InpRecoveryManagement = MARTINGLE;    // Money management: Proportional OR Martingle
bool     InpUseTrailingSLForRecovery   = true;                // Use Trailing Stop Loss In Recovery Trades
input ushort   InpMinProfitTSLR              = 100;                 // Minimum profit to start trailing stop for recovery trades(in points)
input ushort   InpRecoveryTrailingStop       = 50;                  // Recovery Trailing Stop(in points)
input ushort   InpRecoveryTrailingStep       = 20;                  // Recovery Trailing Step(in points)

input group  "Dynamic Recovery";
bool     InpUseDynamicLevelsForRecovery          = false;            // Use Dynamic Levels For Recovery trades

input string   ExponentialMovinaverage                 = "=== EMA For Dynamic Levels Of Recovery ===";
bool     InpUseEmaForDynamicRecoveryLevels       = true;            // Use EMA For Dynamic Levels Increase number of trade
input ushort                                      DSMA = 5;               // DMA: Fast Moving Average Period
input ushort                                      DBMA = 15;              // DMA: Slow Moving Average Period
input ENUM_APPLIED_PRICE   Inp_DMA_applied_price       = PRICE_CLOSE;     // DMA: Type Of Volume
input ENUM_TIMEFRAMES      Inp_DMA_TimeFrame           = PERIOD_H1;       // DMA: Time Frame
input ENUM_MA_METHOD       Inp_DMA_METHOD              = MODE_EMA;        // DMA: Moving Average Mode

input string   STOCHASTIC                              = "=== Stochastic For Dynamic Levels Of Recovery ===";
bool     InpUseStochForDynamicRecoveryLevels     = true;            // Use Stochastic For Dynamic Levels Increase number of trade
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
input string   BOLINGER                                = "=== Bolinger For Dynamic Levels Of Recovery ===";
bool     InpUseBolingerForDynamicRecoveryLevels  = true;            // Use Bolinger For Dynamic Levels  Recovery
input int                  Inp_Bollinger_Ma_Period     = 30;              // Bollinger: Averaging period
input int                  Inp_Bollinger_ma_shift      = 0;               // Bollinger: MA Shift
input double               Inp_Bollinger_Deviation     = 2.2;             // Bollinger: Deviation
input ENUM_APPLIED_PRICE   Inp_Bollinger_applied_price = PRICE_CLOSE;     // Bollinger: applied of price
input ENUM_TIMEFRAMES      Inp_Bollinger_TimeFrame     = PERIOD_H1;       // Bollinger: time frame

//GENERAL GLOBALS
int      DIGIT   = 5;
double   m_adjusted_point   = 0.0;
double   ExtRecoveryTradeDistance         = 0.0;
double   ExtMinProfitRecoveryTrailingStop = 0.0;
double   ExtRecoveryTrailingStop          = 0.0;
double   ExtRecoveryTrailingStep          = 0.0;
double   ExtNewStopLoss                   = 0.0;

//INDICATOR HANDLES
int    handle_iDSMA;
int    handle_iDBMA;
int    handle_iStochastic;
int    handle_iBollinger;

//Graphical interface
//---undef & define properties of objects (color & style)
#include <Controls\Defines.mqh>
//---undef & define properties of Dialog
#undef CONTROLS_DIALOG_COLOR_BORDER_LIGHT
#undef CONTROLS_DIALOG_COLOR_BORDER_DARK
#undef CONTROLS_DIALOG_COLOR_BG
#undef CONTROLS_DIALOG_COLOR_CAPTION_TEXT
#undef CONTROLS_DIALOG_COLOR_CLIENT_BG
#undef CONTROLS_DIALOG_COLOR_CLIENT_BORDER

#define CONTROLS_DIALOG_COLOR_BORDER_LIGHT  clrDarkOrange
#define CONTROLS_DIALOG_COLOR_BORDER_DARK   clrDarkOrange
#define CONTROLS_DIALOG_COLOR_BG            clrDarkOrange
#define CONTROLS_DIALOG_COLOR_CAPTION_TEXT  clrBlack
#define CONTROLS_DIALOG_COLOR_CLIENT_BG     clrLightCyan
#define CONTROLS_DIALOG_COLOR_CLIENT_BORDER clrDarkOrange

#undef  CONTROLS_FONT_NAME
#define CONTROLS_FONT_NAME                  "Stencil"

#include <Controls\Dialog.mqh>
#include <Controls\Label.mqh>
#include <Controls\SpinEdit.mqh>
#include <Controls\Button.mqh>
class MyAppDialog : public CAppDialog
  {
   void              OnClickButtonClose(void)
     {
      //--- destroy application
      int result = MessageBox("Do you want to close the expert?","EXIT",MB_YESNO|MB_ICONQUESTION);
      if(result == IDNO)
         return;
      else
         Destroy();
     }
  };

///Interface Create & Caption
MyAppDialog Interface;
CLabel      Sym;

///Sector1 :Recovery mode
//Line1
CLabel      RecoveryMode;
CBmpButton  RMOnOff;

CLabel      Distancerecoverlevels;
CSpinEdit   SpinDictance;
//Line2
CBmpButton  DRMOnOff;
CLabel      DynamicMode;
//Line3
CBmpButton  EMAOnOff;
CLabel      EMAMethod;
//Line4
CBmpButton  StochOnOff;
CLabel      StochMethod;
//Line5
CBmpButton  BollingerOnOff;
CLabel      BollingerMethod;

///Sector2 : Trailing stop mode
//Line6
CLabel      ReTrail;
CBmpButton  ReTrailOnOff;
//Line7
CLabel      MinimumProfit;
CSpinEdit   SpinMinimumProfit;

CLabel      TrailigStop;
CSpinEdit   SpinTrailigStop;

CLabel      TrailigStep;
CSpinEdit   SpinTrailigStep;

///Sector3 :statment buy and sell
//Line8
CLabel      Statement;
//Line9
CLabel      NumOfBuy;
CLabel      LotOfBuy;
CLabel      ProfOfBuy;
//Line10
CLabel      NumberOfBuy;
CLabel      LotsOfBuy;
CLabel      ProfitOfBuy;
//Line11
CLabel      NumOfSell;
CLabel      LotOfSell;
CLabel      ProfOfSell;
//Line12
CLabel      NumberOfSell;
CLabel      LotsOfSell;
CLabel      ProfitOfSell;

///Sector4:Button close positionss
//Line13
CButton     BtCloseBuys;
CButton     BtCloseAll;
CButton     BtCloseSells;

//Global var for panel(control ea by interface)
bool ExtInpRecovery                            = true;
bool ExtInpUseDynamicLevelsForRecovery         = true;
bool ExtInpUseEmaForDynamicRecoveryLevels      = true;
bool ExtInpUseStochForDynamicRecoveryLevels    = true;
bool ExtInpUseBolingerForDynamicRecoveryLevels = true;
bool ExtInpUseTrailingSLForRecovery            = true;

// if click on close positionss button ==>> not allow recovery
bool Allow_buy_recovery                        = true;
bool Allow_sell_recovery                       = true;

bool g=true;

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
int OnInit()
  {
//---
   if(InpRecoveryTrailingStop!=0 && InpRecoveryTrailingStep==0 && InpUseTrailingSLForRecovery)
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

// sets symbol name
   if(!m_symbol.Name(_Symbol))
      return(INIT_FAILED);

//INSTANTIATE INDICATOR HANDLES
   if(!SetUpIndicatorHandles())
      return(INIT_FAILED);

   TuningSymbol();
//---Create panel
   Panel();
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
//---
   Interface.Destroy(reason);

   Comment("\n\rMWRecovery Removed");
  }
//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
   Panel_Ontick();

   double level;
   bool Recoverybuy_signal  =false;
   bool Recoverysell_signal =false;

   RefreshRates();

//------TrailingSLForRecovery-------------------------------------------------------------------------

   if(InpUseTrailingSLForRecovery && ExtInpUseTrailingSLForRecovery)
      TrailingSLForRecovery();

//........  recovery  .................................................................................

   if(InpRecovery && ExtInpRecovery)
     {
      SettingNewStopLoss();
      CheckRecoverySignal(Recoverybuy_signal,Recoverysell_signal);

      if(Recoverybuy_signal)

         if(FreezeStopsLevels(level))

            OpenPositionRecovery(POSITION_TYPE_BUY,level);


      if(Recoverysell_signal)

         if(FreezeStopsLevels(level))

            OpenPositionRecovery(POSITION_TYPE_SELL,level);
     }
   testtrade();
  }
//+------------------------------------------------------------------+
//| ChartEvent function                                              |
//+------------------------------------------------------------------+
void OnChartEvent(const int id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
  {
//---
   if(Interface.OnEvent(id,lparam,dparam,sparam))
      ChartRedraw();

//----Retreive Value of distance for recovery
   if(id==CHARTEVENT_OBJECT_ENDEDIT && sparam=="SpinDictanceEdit")
     {
      int x = (int)ObjectGetString(0,"SpinDictanceEdit",OBJPROP_TEXT);
      x = MathMax(x,SpinDictance.MinValue());
      x = MathMin(x,SpinDictance.MaxValue());
      SpinDictance.Value(x);
      ExtRecoveryTradeDistance = x * m_adjusted_point;
     }

//----Retreive Value of trailing stop component recovery
   if(id==CHARTEVENT_OBJECT_ENDEDIT && sparam=="SpinMinimumProfitEdit")
     {
      int y = (int)ObjectGetString(0,"SpinMinimumProfitEdit",OBJPROP_TEXT);
      y = MathMax(y,SpinMinimumProfit.MinValue());
      y = MathMin(y,SpinMinimumProfit.MaxValue());
      SpinMinimumProfit.Value(y);
      ExtMinProfitRecoveryTrailingStop = y * m_adjusted_point;
     }

   if(id==CHARTEVENT_OBJECT_ENDEDIT && sparam=="SpinTrailigStopEdit")
     {
      int z = (int)ObjectGetString(0,"SpinTrailigStopEdit",OBJPROP_TEXT);
      z = MathMax(z,SpinTrailigStop.MinValue());
      z = MathMin(z,SpinTrailigStop.MaxValue());
      SpinTrailigStop.Value(z);
      ExtRecoveryTrailingStop = z * m_adjusted_point;
     }

   if(id==CHARTEVENT_OBJECT_ENDEDIT && sparam=="SpinTrailigStepEdit")
     {
      int w = (int)ObjectGetString(0,"SpinTrailigStepEdit",OBJPROP_TEXT);
      w = MathMax(w,SpinTrailigStep.MinValue());
      w = MathMin(w,SpinTrailigStep.MaxValue());
      SpinTrailigStep.Value(w);
      ExtRecoveryTrailingStep = w * m_adjusted_point;
     }


//Control recovery function true or false

   if(id==CHARTEVENT_OBJECT_CLICK && sparam=="RMOnOff")

      if(RMOnOff.Pressed())//without tick show
        {
         ExtInpRecovery = false;
         DRMOnOff.Pressed(true);
         EMAOnOff.Pressed(true);
         StochOnOff.Pressed(true);
         BollingerOnOff.Pressed(true);
        }
      else//with tick show
        {
         ExtInpRecovery = true;
        }

   if(id==CHARTEVENT_OBJECT_CLICK && sparam=="DRMOnOff")

      if(DRMOnOff.Pressed())//without tick show
        {
         ExtInpUseDynamicLevelsForRecovery = false;
         EMAOnOff.Pressed(true);
         StochOnOff.Pressed(true);
         BollingerOnOff.Pressed(true);
         ExtInpUseEmaForDynamicRecoveryLevels = false;
         ExtInpUseStochForDynamicRecoveryLevels = false;
         ExtInpUseBolingerForDynamicRecoveryLevels = false;
        }
      else//with tick show
        {
         ExtInpUseDynamicLevelsForRecovery = true;
         ExtInpUseEmaForDynamicRecoveryLevels = true;
         RMOnOff.Pressed(false);
         EMAOnOff.Pressed(false);
        }

   if(id==CHARTEVENT_OBJECT_CLICK && sparam=="EMAOnOff")

      if(EMAOnOff.Pressed())//without tick show
        {
         ExtInpUseEmaForDynamicRecoveryLevels = false;
        }
      else//with tick show
        {
         ExtInpUseEmaForDynamicRecoveryLevels = true;
         RMOnOff.Pressed(false);
         DRMOnOff.Pressed(false);
        }

   if(id==CHARTEVENT_OBJECT_CLICK && sparam=="StochOnOff")

      if(StochOnOff.Pressed())//without tick show
        {
         ExtInpUseStochForDynamicRecoveryLevels = false;
        }
      else//with tick show
        {
         ExtInpUseStochForDynamicRecoveryLevels = true;
         RMOnOff.Pressed(false);
         DRMOnOff.Pressed(false);
        }

   if(id==CHARTEVENT_OBJECT_CLICK && sparam=="BollingerOnOff")

      if(BollingerOnOff.Pressed())//without tick show
        {
         ExtInpUseBolingerForDynamicRecoveryLevels = false;
        }
      else//with tick show
        {
         ExtInpUseBolingerForDynamicRecoveryLevels = true;
         RMOnOff.Pressed(false);
         DRMOnOff.Pressed(false);
        }
// ema & stoch & bollinger is deactive ==>> dynamic recovery deactive
   if(id==CHARTEVENT_OBJECT_CLICK && (sparam=="EMAOnOff" || sparam=="StochOnOff" || sparam=="BollingerOnOff"))

      if(ExtInpUseEmaForDynamicRecoveryLevels == false && ExtInpUseStochForDynamicRecoveryLevels == false && ExtInpUseBolingerForDynamicRecoveryLevels == false)
         DRMOnOff.Pressed(true);

//Control recovery trailing stop true or false

   if(id==CHARTEVENT_OBJECT_CLICK && sparam=="ReTrailOnOff")

      if(ReTrailOnOff.Pressed())//without tick show
        {
         ExtInpUseTrailingSLForRecovery = false;
        }
      else//with tick show
        {
         ExtInpUseTrailingSLForRecovery = true;
        }

//--- Close positionss by button
   if(id==CHARTEVENT_OBJECT_CLICK && sparam=="BtCloseBuys")
     {
      int ans = MessageBox("Are you sure to close all BUY positions?","Close Positions",MB_YESNO | MB_ICONQUESTION);

      if(ans == IDYES)
        {
         Allow_buy_recovery=false;
         ClosePosition("Buys");
        }
     }

   if(id==CHARTEVENT_OBJECT_CLICK && sparam=="BtCloseAll")
     {
      int ans = MessageBox("Are you sure to close ALL positions?","Close Positions",MB_YESNO | MB_ICONQUESTION);

      if(ans == IDYES)
        {
         Allow_buy_recovery=false;
         Allow_sell_recovery=false;
         ClosePosition("All");
        }
     }

//---
   if(id==CHARTEVENT_OBJECT_CLICK && sparam=="BtCloseSells")
     {
      int ans = MessageBox("Are you sure to close all SELL positions?","Close Positions",MB_YESNO | MB_ICONQUESTION);

      if(ans == IDYES)
        {
         Allow_sell_recovery=false;
         ClosePosition("Sells");
        }
     }
  }
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Refreshes the symbol quotes data                                 |
//+------------------------------------------------------------------+
bool RefreshRates(void)
  {
//--- refresh rates
   if(!m_symbol.RefreshRates())
     {
      Print("RefreshRates error");
      return(false);
     }
//--- protection against the return value of "zero"
   if(m_symbol.Ask()==0 || m_symbol.Bid()==0)
      return(false);
//---
   return(true);
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Tuning Symbol                                                    |
//+------------------------------------------------------------------+
void TuningSymbol()
  {
// m_trade.SetTypeFillingBySymbol(Symbol());
   int digits_adjust=1;

   if(StringSubstr(Symbol(),0,6)== "XAUUSD")
      if(m_symbol.Digits()==3)
         digits_adjust=10;

   m_adjusted_point=m_symbol.Point()*digits_adjust;
//--- tuning for 3 or 5 digits

   ExtNewStopLoss                   = InpSLIfUsingRecovery          * m_adjusted_point;

   ExtRecoveryTradeDistance         = InpRecoveryTradeDistance      * m_adjusted_point;

   ExtMinProfitRecoveryTrailingStop = InpMinProfitTSLR              * m_adjusted_point;
   ExtRecoveryTrailingStop          = InpRecoveryTrailingStop       * m_adjusted_point;
   ExtRecoveryTrailingStep          = InpRecoveryTrailingStep       * m_adjusted_point;

  }
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Check the correctness of the position volume                     |
//+------------------------------------------------------------------+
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

//+------------------------------------------------------------------+
//| Check Freeze and Stops levels                                    |
//+------------------------------------------------------------------+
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
   ArrayFree(arr_buffer);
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
//SET UP REQUIRED INDICATOR HANDLES (arrays because of multi-symbol capability in EA)
bool SetUpIndicatorHandles()
  {
   if(InpRecovery && ExtInpRecovery)
      if(InpUseDynamicLevelsForRecovery && ExtInpUseDynamicLevelsForRecovery)
        {
         if(InpUseEmaForDynamicRecoveryLevels && ExtInpUseEmaForDynamicRecoveryLevels)
           {
            handle_iDBMA=iMA(Symbol(),Inp_DMA_TimeFrame,DBMA,0,Inp_DMA_METHOD, Inp_DMA_applied_price);
            if(handle_iDBMA==INVALID_HANDLE)
              {
               PrintFormat("Failed to create handle of the iDBMA 1 indicator for the symbol %s/%s, error code %d",
                           Symbol(),
                           EnumToString(Inp_DMA_TimeFrame),
                           GetLastError());
               return false;
              }
            handle_iDSMA=iMA(Symbol(),Inp_DMA_TimeFrame,DSMA,0,Inp_DMA_METHOD, Inp_DMA_applied_price);
            if(handle_iDSMA==INVALID_HANDLE)
              {
               PrintFormat("Failed to create handle of the iDSMA 1 indicator for the symbol %s/%s, error code %d",
                           Symbol(),
                           EnumToString(Inp_DMA_TimeFrame),
                           GetLastError());
               return false;
              }
           }

         if(InpUseStochForDynamicRecoveryLevels && ExtInpUseStochForDynamicRecoveryLevels)
           {
            handle_iStochastic=iStochastic(Symbol(),Inp_Stoch_TimeFrame,Inp_Stoch_KPeriod,Inp_Stoch_dPeriod,Inp_Stoch_Slowing,Inp_Stoch_MA_METHOD,Inp_Stoch_price_field);
            if(handle_iStochastic==INVALID_HANDLE)
              {
               PrintFormat("Failed to create handle of the iStoch indicator for the symbol %s/%s, error code %d",
                           Symbol(),
                           EnumToString(Inp_Stoch_TimeFrame),
                           GetLastError());
               return false;
              }
           }//InpUseStochForDynamicRecoveryLevels
         if(InpUseBolingerForDynamicRecoveryLevels && ExtInpUseBolingerForDynamicRecoveryLevels)
           {
            handle_iBollinger=iBands(Symbol(),Inp_Bollinger_TimeFrame,Inp_Bollinger_Ma_Period,Inp_Bollinger_ma_shift,Inp_Bollinger_Deviation,Inp_Bollinger_applied_price);
            if(handle_iBollinger==INVALID_HANDLE)
              {
               PrintFormat("Failed to create handle of the iBands indicator for the symbol %s/%s, error code %d",
                           Symbol(),
                           EnumToString(Inp_Bollinger_TimeFrame),
                           GetLastError());
               return false;
              }
           }//InpUseBolingerForDynamicRecoveryLevels

        }//All completed without errors so return true
   return true;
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
void CalculateAllPositions(int &count_buys,double &volume_buys,double &volume_biggest_buys,double &Profit_Buys,
                           int &count_sells,double &volume_sells,double &volume_biggest_sells,double &Profit_Sells)
  {
   count_buys  =0;
   volume_buys   = 0.0;
   volume_biggest_buys  = 0.0;
   Profit_Buys=0.0;
   count_sells =0.0;
   volume_sells  = 0.0;
   volume_biggest_sells = 0.0;
   Profit_Sells=0.0;
   for(int i=PositionsTotal()-1; i>=0; i--)
      if(m_position.SelectByIndex(i)) // selects the position by index for further access to its properties
         if(m_position.Symbol()==m_symbol.Name())

            if(m_position.PositionType()==POSITION_TYPE_BUY)
              {
               count_buys++;
               volume_buys+=m_position.Volume();
               Profit_Buys+=m_position.Profit();
               if(m_position.Volume()>volume_biggest_buys)
                  volume_biggest_buys=m_position.Volume();
              }
            else
               if(m_position.PositionType()==POSITION_TYPE_SELL)
                 {
                  count_sells++;
                  volume_sells+=m_position.Volume();
                  Profit_Sells+=m_position.Profit();
                  if(m_position.Volume()>volume_biggest_sells)
                     volume_biggest_sells=m_position.Volume();
                 }

  }
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Check Recovery Signal                                            |
//+------------------------------------------------------------------+
void CheckRecoverySignal(bool &Recoverybuy_signal,bool &Recoverysell_signal)
  {
   Recoverybuy_signal  =false;
   Recoverysell_signal =false;

   bool DMA_buy   = false;
   bool DMA_sell  = false;

   bool Stoch_buy  =false;
   bool Stoch_sell =false;

   bool bollinger_buyRecovery  =false;
   bool bollinger_sellRecovery =false;

   if(CalclateAllowBuyRecovery())
     {
      CheckDMASignal(DMA_buy,DMA_sell);
      CheckStochSignal(Stoch_buy,Stoch_sell);
      CheckBollingerRecoverySignal(bollinger_buyRecovery,bollinger_sellRecovery);
      if(DMA_buy || Stoch_buy || bollinger_buyRecovery)
         Recoverybuy_signal = true;
     }

   if(CalclateAllowSellRecovery())
     {
      CheckDMASignal(DMA_buy,DMA_sell);
      CheckStochSignal(Stoch_buy,Stoch_sell);
      CheckBollingerRecoverySignal(bollinger_buyRecovery,bollinger_sellRecovery);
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
   double Profit_Buys=0.0;
   int count_sells=0;
   double volume_sells=0.0;
   double volume_biggest_sells=0.0;
   double Profit_Sells=0.0;
   CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,Profit_Buys,
                         count_sells,volume_sells,volume_biggest_sells,Profit_Sells);

   double OpenPrice[];

   if(count_buys>0)
     {
      ArrayResize(OpenPrice,count_buys);
     }

   short x=0;
   double FirstOpenPrice,DistanceLoss=0;

   for(int i=PositionsTotal()-1; i>=0; i--)

      if(m_position.SelectByIndex(i)) // selects the position by index for further access to its properties

         if(m_position.Symbol()==m_symbol.Name() && m_position.PositionType()==POSITION_TYPE_BUY)

           {
            OpenPrice[x] = m_position.PriceOpen();
            x++;
           }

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
   double Profit_Buys=0.0;
   int count_sells=0;
   double volume_sells=0.0;
   double volume_biggest_sells=0.0;
   double Profit_Sells=0.0;
   CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,Profit_Buys,
                         count_sells,volume_sells,volume_biggest_sells,Profit_Sells);

   double OpenPrice[];

   if(count_sells>0)
     {
      ArrayResize(OpenPrice,count_sells);
     }
   short x=0;
   double FirstOpenPrice,DistanceLoss=0;

   for(int i=PositionsTotal()-1; i>=0; i--)

      if(m_position.SelectByIndex(i)) // selects the position by index for further access to its properties

         if(m_position.Symbol()==m_symbol.Name() && m_position.PositionType()==POSITION_TYPE_SELL)

           {
            OpenPrice[x] = m_position.PriceOpen();
            x++;
           }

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

   return (signal);
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Check DMA Signal  For Recovery                                   |
//+------------------------------------------------------------------+
void CheckDMASignal(bool &DMA_buy,bool &DMA_sell)
  {
   DMA_buy = false;
   DMA_sell = false;
   if(!InpUseDynamicLevelsForRecovery || !ExtInpUseDynamicLevelsForRecovery)
     {
      DMA_buy = true;
      DMA_sell = true;
     }
   else
      if((InpUseDynamicLevelsForRecovery && InpUseEmaForDynamicRecoveryLevels)
         || (ExtInpUseDynamicLevelsForRecovery && ExtInpUseEmaForDynamicRecoveryLevels))
        {
         double DsMA[];
         ArraySetAsSeries(DsMA,true);
         double DbMA[];
         ArraySetAsSeries(DbMA,true);

         int start_pos=0,count=3;

         if(!iGetArray(handle_iDBMA,0,start_pos,count,DbMA)||!iGetArray(handle_iDSMA,0,start_pos,count,DsMA))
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
void CheckStochSignal(bool &Stoch_buy,bool &Stoch_sell)
  {
   Stoch_buy  =false;
   Stoch_sell =false;
   if(!InpUseDynamicLevelsForRecovery || !ExtInpUseDynamicLevelsForRecovery)
     {
      Stoch_buy  = true;
      Stoch_sell = true;
     }
   else
      if((InpUseDynamicLevelsForRecovery && InpUseStochForDynamicRecoveryLevels)
         || (ExtInpUseDynamicLevelsForRecovery && ExtInpUseStochForDynamicRecoveryLevels))
        {
         double  Main[],Signal[];
         ArraySetAsSeries(Main,true);
         ArraySetAsSeries(Signal,true);

         int start_pos=0,count=5;

         if(!iGetArray(handle_iStochastic,0,start_pos,count,Main) ||
            !iGetArray(handle_iStochastic,1,start_pos,count,Signal))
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
void CheckBollingerRecoverySignal(bool &bollinger_buyRecovery,bool &bollinger_sellRecovery)
  {
   bollinger_buyRecovery  =false;
   bollinger_sellRecovery =false;

   if(!InpUseDynamicLevelsForRecovery || !ExtInpUseDynamicLevelsForRecovery)
     {
      bollinger_buyRecovery  = true;
      bollinger_sellRecovery = true;
     }
   else
      if((InpUseDynamicLevelsForRecovery && InpUseBolingerForDynamicRecoveryLevels)
         || (ExtInpUseDynamicLevelsForRecovery && ExtInpUseBolingerForDynamicRecoveryLevels))
        {
         MqlRates rates[];
         double bands_upper_array[],bands_lower_array[],bands_middle_array[];
         ArraySetAsSeries(rates,true);
         ArraySetAsSeries(bands_upper_array,true);
         ArraySetAsSeries(bands_lower_array,true);
         ArraySetAsSeries(bands_middle_array,true);

         int start_pos=0,count=3;

         if(!iGetArray(handle_iBollinger,UPPER_BAND,start_pos,count,bands_upper_array) ||
            !iGetArray(handle_iBollinger,LOWER_BAND,start_pos,count,bands_lower_array) ||
            !iGetArray(handle_iBollinger,BASE_LINE,start_pos,count,bands_middle_array) ||
            CopyRates(m_symbol.Name(),0,start_pos,count,rates) < count)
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
   string ExtComment="";
   double volume=0;
   double sl=0;
   double tp=0;
   for(int i=PositionsTotal()-1; i>=0; i--)
      if(m_position.SelectByIndex(i)) // selects the position by index for further access to its properties
         if(m_position.Symbol()==m_symbol.Name())
            if(m_position.PositionType()==pos_type)
              {
               volume     = m_position.Volume();
               sl         = m_position.StopLoss();
               tp         = m_position.TakeProfit();
               ExtComment = m_position.Comment()+"Recovery";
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

      if(Allow_buy_recovery==true)//check press close all buys button

         OpenBuyRecovery(volume,sl,tp,ExtComment);

//--- sell
   if(pos_type==POSITION_TYPE_SELL)

      if(Allow_sell_recovery==true)//check press close all sells button

         OpenSellRecovery(volume,sl,tp,ExtComment);

  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Open Buy position Recovery                                       |
//+------------------------------------------------------------------+
void OpenBuyRecovery(double volume,double sl,double tp,string ExtComment)
  {
   sl=m_symbol.NormalizePrice(sl);
   tp=m_symbol.NormalizePrice(tp);

   double long_lot=volume;
   if(m_symbol.LotsLimit()>0.0)
     {
      int count_buys=0;
      double volume_buys=0.0;
      double volume_biggest_buys=0.0;
      double Profit_Buys=0.0;
      int count_sells=0;
      double volume_sells=0.0;
      double volume_biggest_sells=0.0;
      double Profit_Sells=0.0;
      CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,Profit_Buys,
                            count_sells,volume_sells,volume_biggest_sells,Profit_Sells);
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
      if(m_trade.Buy(long_lot,m_symbol.Name(),m_symbol.Ask(),sl,tp,ExtComment)) // CTrade::Buy -> "true"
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
void OpenSellRecovery(double volume,double sl,double tp,string ExtComment)
  {
   sl=m_symbol.NormalizePrice(sl);
   tp=m_symbol.NormalizePrice(tp);

   double short_lot=volume;
   if(m_symbol.LotsLimit()>0.0)
     {
      int count_buys=0;
      double volume_buys=0.0;
      double volume_biggest_buys=0.0;
      double Profit_Buys=0.0;
      int count_sells=0;
      double volume_sells=0.0;
      double volume_biggest_sells=0.0;
      double Profit_Sells=0.0;
      CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,Profit_Buys,
                            count_sells,volume_sells,volume_biggest_sells,Profit_Sells);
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
      if(m_trade.Sell(short_lot,m_symbol.Name(),m_symbol.Bid(),sl,tp,ExtComment)) // CTrade::Sell -> "true"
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
//+------------------------------------------------------------------+
void TrailingSLForRecovery()
  {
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
         if(m_position.Symbol()== m_symbol.Name())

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

   if(volume_buys>0)
      OpenPrice_Buys  = m_symbol.NormalizePrice(SumOfWeight_buys /volume_buys)  ;

   if(volume_sells>0)
      OpenPrice_Sells = m_symbol.NormalizePrice(SumOfWeight_sells/volume_sells) ;

   if(InpRecoveryTrailingStop==0)
      return;

   for(int i=0 ; i<=PositionsTotal()-1 ; i++) // returns the number of open positions
      if(m_position.SelectByIndex(i))
         if(m_position.Symbol()==m_symbol.Name())

            if(m_position.PositionType()==POSITION_TYPE_BUY)
              {
               if(count_buys>1)

                  if(m_symbol.Bid()-OpenPrice_Buys>ExtMinProfitRecoveryTrailingStop)

                     if(m_symbol.Bid()-OpenPrice_Buys>ExtRecoveryTrailingStop+ExtRecoveryTrailingStep)

                        if(m_position.StopLoss()<m_symbol.Bid()-(ExtRecoveryTrailingStop+ExtRecoveryTrailingStep))

                           if(((m_position.TakeProfit()-m_symbol.Ask())>(m_symbol.FreezeLevel()*m_symbol.Point())
                               && (m_position.TakeProfit()-m_symbol.Ask())>(m_symbol.FreezeLevel()*m_symbol.Point()))
                              || m_position.TakeProfit()==0)
                              if((ExtRecoveryTrailingStop>((m_symbol.StopsLevel()+2)*m_symbol.Point()))
                                 && (ExtRecoveryTrailingStop>((m_symbol.FreezeLevel()+2)*m_symbol.Point())))

                                 if(!m_trade.PositionModify(m_position.Ticket(),m_symbol.NormalizePrice(m_symbol.Bid()-ExtRecoveryTrailingStop),m_position.TakeProfit()))

                                    Print("Modify BUY ",m_position.Ticket()," Position -> false. Result Retcode: ",m_trade.ResultRetcode(),", description of result: ",m_trade.ResultRetcodeDescription());
              }
            else
               if(m_position.PositionType()==POSITION_TYPE_SELL)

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
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
void Panel()
  {
   int count_buys=0;
   double volume_buys=0.0;
   double volume_biggest_buys=0.0;
   double Profit_Buys=0.0;
   int count_sells=0;
   double volume_sells=0.0;
   double volume_biggest_sells=0.0;
   double Profit_Sells=0.0;
   CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,Profit_Buys,
                         count_sells,volume_sells,volume_biggest_sells,Profit_Sells);


//---Start Interface Create & (Header Line)
   Interface.Create(ChartID(),"MWRecovery",0,10,50,512,450);
   Interface.Caption("                                         MWRecovery");

//---Symbol name create(Label)
   Sym.Create(ChartID(),"symbol",0,0,0,0,0);
   Sym.Text("("+_Symbol+")");
   Sym.Font("Trebuchet MS");
   Sym.FontSize(9);
   Interface.Add(Sym);
   Sym.Shift(280,-23);
//---
//Line1
//---Recovery Mode allow create(Label)
   int W=20,H=4;
   RecoveryMode.Create(ChartID(),"Recovery Mode",0,0,0,0,0);
   RecoveryMode.Font("Times New Roman Bold");
   RecoveryMode.FontSize(11);
   RecoveryMode.Text("Recovery Mode");
   Interface.Add(RecoveryMode);
   RecoveryMode.Shift(W,H);
//---Check box Recovery Mode On Off(BmpButton-Check box)
   RMOnOff.Create(ChartID(),"RMOnOff",0,0,0,0,0);
   RMOnOff.BmpNames("\\Include\\Controls\\res\\CheckBoxOn.bmp","\\Include\\Controls\\res\\CheckBoxOff.bmp");
   Interface.Add(RMOnOff);
   RMOnOff.Shift(W-17,H+2);

//---Distance Recovery create(Label)
   Distancerecoverlevels.Create(ChartID(),"Distance of recovery levels",0,0,0,0,0);
   Distancerecoverlevels.Font("Times New Roman");
   Distancerecoverlevels.Text("Distance(in point) :");
   Interface.Add(Distancerecoverlevels);
   Distancerecoverlevels.Shift(293,4);
//---SpinEdit for Dictance Rcovery level(SpinEdit)
   SpinDictance.Create(ChartID(),"SpinDictance",0,0,0,60,25);
   SpinDictance.MinValue(20);
   SpinDictance.MaxValue(5000);
   SpinDictance.Value(InpRecoveryTradeDistance);
   ObjectSetInteger(ChartID(),"SpinDictanceEdit",OBJPROP_READONLY,false);
   Interface.Add(SpinDictance);
   SpinDictance.Shift(431,2);
//---
//Lin2
//---Dynamic Recovery Mode allow create(Label)
   DynamicMode.Create(ChartID(),"Dynamic Mode",0,0,0,0,0);
   DynamicMode.Font("Times New Roman");
   DynamicMode.FontSize(11);
   DynamicMode.Text("Dynamic Recovery Mode");
   Interface.Add(DynamicMode);
   DynamicMode.Shift(W+45,H+21);
//---Check box Dynamic Recovery Mode On Off(BmpButton-Check box)
   DRMOnOff.Create(ChartID(),"DRMOnOff",0,0,0,0,0);
   DRMOnOff.BmpNames("\\Include\\Controls\\res\\CheckBoxOn.bmp","\\Include\\Controls\\res\\CheckBoxOff.bmp");
   Interface.Add(DRMOnOff);
   DRMOnOff.Shift(W+45-17,H+21+2);

//---
//Line3
//---EMA Dynamic Recovery Method allow create(Label)
   EMAMethod.Create(ChartID(),"EMA Method",0,0,0,0,0);
   EMAMethod.Font("Times New Roman");
   EMAMethod.Text("EMA Dynamic Recovery Method");
   Interface.Add(EMAMethod);
   EMAMethod.Shift(W+45+45,H+21+21);
//---Check box EMA Dynamic Recovery Method On Off(BmpButton-Check box)
   EMAOnOff.Create(ChartID(),"EMAOnOff",0,0,0,0,0);
   EMAOnOff.BmpNames("\\Include\\Controls\\res\\CheckBoxOn.bmp","\\Include\\Controls\\res\\CheckBoxOff.bmp");
   Interface.Add(EMAOnOff);
   EMAOnOff.Shift(W+45+45-17,H+21+21+2);
//---
//Line4
//---Stoch Dynamic Recovery Method allow create(Label)
   StochMethod.Create(ChartID(),"Stoch Method",0,0,0,0,0);
   StochMethod.Font("Times New Roman");
   StochMethod.Text("Stoch Dynamic Recovery Method");
   Interface.Add(StochMethod);
   StochMethod.Shift(W+45+45,H+21+21+15);
//---Check box Stoch Dynamic Recovery Method On Off(BmpButton-Check box)
   StochOnOff.Create(ChartID(),"StochOnOff",0,0,0,0,0);
   StochOnOff.BmpNames("\\Include\\Controls\\res\\CheckBoxOn.bmp","\\Include\\Controls\\res\\CheckBoxOff.bmp");
   Interface.Add(StochOnOff);
   StochOnOff.Shift(W+45+45-17,H+21+21+15+2);
//---
//Line5
//---Bollinger Dynamic Recovery Method allow create(Label)
   BollingerMethod.Create(ChartID(),"Bollinger Method",0,0,0,0,0);
   BollingerMethod.Font("Times New Roman");
   BollingerMethod.Text("Bollinger Dynamic Recovery Method");
   Interface.Add(BollingerMethod);
   BollingerMethod.Shift(W+45+45,H+21+21+15+15);
//---Check box Bollinger Dynamic Recovery Method On Off(BmpButton-Check box)
   BollingerOnOff.Create(ChartID(),"BollingerOnOff",0,0,0,0,0);
   BollingerOnOff.BmpNames("\\Include\\Controls\\res\\CheckBoxOn.bmp","\\Include\\Controls\\res\\CheckBoxOff.bmp");
   Interface.Add(BollingerOnOff);
   BollingerOnOff.Shift(W+45+45-17,H+21+21+15+15+2);
//---
///Sector2
//Line6
//---Recovery Mode allow create(Label)

   ReTrail.Create(ChartID(),"ReTrail",0,0,0,0,0);
   ReTrail.Font("Times New Roman Bold");
   ReTrail.FontSize(11);
   ReTrail.Text("Recovery Trailing Stop (in point)");
   Interface.Add(ReTrail);
   ReTrail.Shift(W,H+21+21+15+15+30);
//---Check box Recovery Mode On Off(BmpButton-Check box)
   ReTrailOnOff.Create(ChartID(),"ReTrailOnOff",0,0,0,0,0);
   ReTrailOnOff.BmpNames("\\Include\\Controls\\res\\CheckBoxOn.bmp","\\Include\\Controls\\res\\CheckBoxOff.bmp");
   Interface.Add(ReTrailOnOff);
   ReTrailOnOff.Shift(W-17,H+21+21+15+15+30+2);
//---
//Line7
//---Min Profit TSL create(Label)
   MinimumProfit.Create(ChartID(),"MinimumProfit",0,0,0,0,0);
   MinimumProfit.Font("Times New Roman");
//MinimumProfit.FontSize(9);
   MinimumProfit.Text("Minimum Profit :");
   Interface.Add(MinimumProfit);
   MinimumProfit.Shift(2,H+21+21+15+15+30+21+13);
//---SpinEdit for Profit TSL(SpinEdit)
   SpinMinimumProfit.Create(ChartID(),"SpinMinimumProfit",0,0,0,55,25);
   SpinMinimumProfit.MinValue(20);
   SpinMinimumProfit.MaxValue(9000);
   SpinMinimumProfit.Value(InpMinProfitTSLR);
   ObjectSetInteger(ChartID(),"SpinMinimumProfitEdit",OBJPROP_READONLY,false);
   Interface.Add(SpinMinimumProfit);
   SpinMinimumProfit.Shift(126,H+21+21+15+15+30+21+11);
//---
//---Trailing Stop create(Label)
   TrailigStop.Create(ChartID(),"TrailigStop",0,0,0,0,0);
   TrailigStop.Font("Times New Roman");
//TrailigStop.FontSize(9);
   TrailigStop.Text("Trailig Stop :");
   Interface.Add(TrailigStop);
   TrailigStop.Shift(190,H+21+21+15+15+30+21+13);
//---SpinEdit for Trailig Stop(SpinEdit)
   SpinTrailigStop.Create(ChartID(),"SpinTrailigStop",0,0,0,55,25);
   SpinTrailigStop.MinValue(10);
   SpinTrailigStop.MaxValue(5000);
   SpinTrailigStop.Value(InpRecoveryTrailingStop);
   ObjectSetInteger(ChartID(),"SpinTrailigStopEdit",OBJPROP_READONLY,false);
   Interface.Add(SpinTrailigStop);
   SpinTrailigStop.Shift(282,H+21+21+15+15+30+21+11);
//---
//---Trailing Step create(Label)
   TrailigStep.Create(ChartID(),"TrailigStep",0,0,0,0,0);
   TrailigStep.Font("Times New Roman");
//TrailigStep.FontSize(9);
   TrailigStep.Text("Trailig Step :");
   Interface.Add(TrailigStep);
   TrailigStep.Shift(345,H+21+21+15+15+30+21+13);
//---SpinEdit for Trailig Step(SpinEdit)
   SpinTrailigStep.Create(ChartID(),"SpinTrailigStep",0,0,0,55,25);
   SpinTrailigStep.MinValue(5);
   SpinTrailigStep.MaxValue(5000);
   SpinTrailigStep.Value(InpRecoveryTrailingStep);
   ObjectSetInteger(ChartID(),"SpinTrailigStepEdit",OBJPROP_READONLY,false);
   Interface.Add(SpinTrailigStep);
   SpinTrailigStep.Shift(436,H+21+21+15+15+30+21+11);
//---
///Sector3
//Line8
//---Statement create(Label)
   Statement.Create(ChartID(),"Statement",0,0,0,0,0);
   Statement.Font("Times New Roman Bold");
   Statement.FontSize(12);
   Statement.Text("Statement :");
   Interface.Add(Statement);
   Statement.Shift(2,170);

//Line9
//---Num Of Buy create(Label)
   NumOfBuy.Create(ChartID(),"NumOfBuy",0,0,0,0,0);
   NumOfBuy.Font("Times New Roman");
//TrailigStep.FontSize(9);
   NumOfBuy.Text("Number Of Buys");
   Interface.Add(NumOfBuy);
   NumOfBuy.Shift(22,205);

//---Lot Of Buy create(Label)
   LotOfBuy.Create(ChartID(),"LotOfBuy",0,0,0,0,0);
   LotOfBuy.Font("Times New Roman");
//TrailigStep.FontSize(9);
   LotOfBuy.Text("Lot Of Buys");
   Interface.Add(LotOfBuy);
   LotOfBuy.Shift(200,205);

//---Prof Of Buy create(Label)
   ProfOfBuy.Create(ChartID(),"ProfOfBuy",0,0,0,0,0);
   ProfOfBuy.Font("Times New Roman");
//TrailigStep.FontSize(9);
   ProfOfBuy.Text("Profit/Loss Of Buys");
   Interface.Add(ProfOfBuy);
   ProfOfBuy.Shift(333,205);

//Line10
//---Label for Num Of Buy(Label)
   NumberOfBuy.Create(ChartID(),"NumberOfBuy",0,0,0,55,25);
   NumberOfBuy.Text((string)count_buys);
   Interface.Add(NumberOfBuy);
   NumberOfBuy.Shift(69,225);

//---Label for Lots Of Buy(Label)
   LotsOfBuy.Create(ChartID(),"LotsOfBuy",0,0,0,55,25);
   LotsOfBuy.Text((string)volume_buys);
   Interface.Add(LotsOfBuy);
   LotsOfBuy.Shift(226,225);

//---Label for Profit Of Buy(Label)
   ProfitOfBuy.Create(ChartID(),"ProfitOfBuy",0,0,0,55,25);
   ProfitOfBuy.Text((string)Profit_Buys);
   Interface.Add(ProfitOfBuy);
   ProfitOfBuy.Shift(383,225);

//Line11
//---Num Of Sell create(Label)
   NumOfSell.Create(ChartID(),"NumOfSell",0,0,0,0,0);
   NumOfSell.Font("Times New Roman");
//TrailigStep.FontSize(9);
   NumOfSell.Text("Number Of Sells");
   Interface.Add(NumOfSell);
   NumOfSell.Shift(22,255);

//---Lot Of Sell create(Label)
   LotOfSell.Create(ChartID(),"LotOfSell",0,0,0,0,0);
   LotOfSell.Font("Times New Roman");
//TrailigStep.FontSize(9);
   LotOfSell.Text("Lot Of Sells");
   Interface.Add(LotOfSell);
   LotOfSell.Shift(200,255);

//---Prof Of Sell create(Label)
   ProfOfSell.Create(ChartID(),"ProfOfSell",0,0,0,0,0);
   ProfOfSell.Font("Times New Roman");
//TrailigStep.FontSize(9);
   ProfOfSell.Text("Profit/Loss Of Sells");
   Interface.Add(ProfOfSell);
   ProfOfSell.Shift(333,255);

//Line12
//---Label for Num Of Sell(Label)
   NumberOfSell.Create(ChartID(),"NumberOfSell",0,0,0,55,25);
   NumberOfSell.Text((string)count_sells);
   Interface.Add(NumberOfSell);
   NumberOfSell.Shift(69,275);

//---Label for Lots Of Sell(Label)
   LotsOfSell.Create(ChartID(),"LotsOfSell",0,0,0,55,25);
   LotsOfSell.Text((string)volume_sells);
   Interface.Add(LotsOfSell);
   LotsOfSell.Shift(226,275);

//---Label for Profit Of Sell(Label)
   ProfitOfSell.Create(ChartID(),"ProfitOfSell",0,0,0,55,25);
   ProfitOfSell.Text((string)Profit_Sells);
   Interface.Add(ProfitOfSell);
   ProfitOfSell.Shift(383,275);

//---
///Sector4
//Line13
//---Close Buys create(Button)
   BtCloseBuys.Create(ChartID(),"BtCloseBuys",0,0,0,140,50);
   BtCloseBuys.Font("Times New Roman");
//TrailigStep.FontSize(9);
   BtCloseBuys.ColorBackground(clrDarkTurquoise);
   BtCloseBuys.Text("Close All Buys");
   Interface.Add(BtCloseBuys);
   BtCloseBuys.Shift(15,310);

//---Close All create(Button)
   BtCloseAll.Create(ChartID(),"BtCloseAll",0,0,0,140,50);
   BtCloseAll.Font("Times New Roman");
//TrailigStep.FontSize(9);
   BtCloseAll.Text("Close All");
   Interface.Add(BtCloseAll);
   BtCloseAll.Shift(15+162,310);

//---Close Sells create(Button)
   BtCloseSells.Create(ChartID(),"BtCloseSells",0,0,0,140,50);
   BtCloseSells.Font("Times New Roman");
//TrailigStep.FontSize(9);
   BtCloseSells.ColorBackground(clrSalmon);
   BtCloseSells.Text("Close All Sells");
   Interface.Add(BtCloseSells);
   BtCloseSells.Shift(15+162+162,310);


//---Run Interface
   Interface.Run();
  }
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//|Updating the content of the interface inside the On Tick function.|
//+------------------------------------------------------------------+
void Panel_Ontick()
  {
   int count_buys=0;
   double volume_buys=0.0;
   double volume_biggest_buys=0.0;
   double Profit_Buys=0.0;
   int count_sells=0;
   double volume_sells=0.0;
   double volume_biggest_sells=0.0;
   double Profit_Sells=0.0;
   CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,Profit_Buys,
                         count_sells,volume_sells,volume_biggest_sells,Profit_Sells);


//---Label for Num Of Buy(Label)
   NumberOfBuy.Text((string)count_buys);

//---Label for Lots Of Buy(Label)
   LotsOfBuy.Text(DoubleToString(NormalizeDouble(volume_buys,2),2));

//---Label for Profit Of Buy(Label)
   double pr_buy =NormalizeDouble(Profit_Buys,2);
   if(pr_buy>0)
      ProfitOfBuy.Color(clrGreen);
   else
      if(pr_buy<0)
         ProfitOfBuy.Color(clrCrimson);
   ProfitOfBuy.Text(DoubleToString(pr_buy,2));


//---Label for Num Of Sell(Label)
   NumberOfSell.Text((string)count_sells);

//---Label for Lots Of Sell(Label)
   LotsOfSell.Text(DoubleToString(NormalizeDouble(volume_sells,2),2));

//---Label for Profit Of Sell(Label)
   double pr_sell =NormalizeDouble(Profit_Sells,2);
   if(pr_sell>0)
      ProfitOfSell.Color(clrGreen);
   else
      if(pr_sell<0)
         ProfitOfSell.Color(clrCrimson);
   ProfitOfSell.Text(DoubleToString(pr_sell,2));

  }
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| Close Orders by click on button                                  |
//+------------------------------------------------------------------+
void ClosePosition(string Type)
  {
   for(int i=PositionsTotal()-1 ; i>=0 ; i--) // returns the number of open positions
      if(m_position.SelectByIndex(i))
         if(m_position.Symbol()==m_symbol.Name())

            if(Type=="Buys")
              {
               if(m_position.PositionType()==POSITION_TYPE_BUY)

                  if(!m_trade.PositionClose(m_position.Ticket(),-1))

                     Print("Close BUY ",m_position.Ticket()," Position -> false. Result Retcode: ",m_trade.ResultRetcode(),", description of result: ",m_trade.ResultRetcodeDescription());
              }
            else
               if(Type=="Sells")
                 {
                  if(m_position.PositionType()==POSITION_TYPE_SELL)

                     if(!m_trade.PositionClose(m_position.Ticket(),-1))

                        Print("Close SELL ",m_position.Ticket()," Position -> false. Result Retcode: ",m_trade.ResultRetcode(),", description of result: ",m_trade.ResultRetcodeDescription());
                 }
               else
                  if(Type=="All")
                    {
                     if(m_position.PositionType()==POSITION_TYPE_BUY)
                       {
                        if(!m_trade.PositionClose(m_position.Ticket(),-1))

                           Print("Close BUY ",m_position.Ticket()," Position -> false. Result Retcode: ",m_trade.ResultRetcode(),", description of result: ",m_trade.ResultRetcodeDescription());
                       }
                     else
                        if(m_position.PositionType()==POSITION_TYPE_SELL)
                          {
                           if(!m_trade.PositionClose(m_position.Ticket(),-1))

                              Print("Close SELL ",m_position.Ticket()," Position -> false. Result Retcode: ",m_trade.ResultRetcode(),", description of result: ",m_trade.ResultRetcodeDescription());
                          }
                    }

   Allow_buy_recovery=true;
   Allow_sell_recovery=true;
  }
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| Setting new stop loss for trades                                 |
//+------------------------------------------------------------------+
void SettingNewStopLoss()
  {
   int count_buys=0;
   double volume_buys=0.0;
   double volume_biggest_buys=0.0;
   double Profit_Buys=0.0;
   int count_sells=0;
   double volume_sells=0.0;
   double volume_biggest_sells=0.0;
   double Profit_Sells=0.0;
   CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,Profit_Buys,
                         count_sells,volume_sells,volume_biggest_sells,Profit_Sells);

   for(int i=PositionsTotal()-1 ; i>=0 ; i--) // returns the number of open positions
      if(m_position.SelectByIndex(i))
         if(m_position.Symbol()==m_symbol.Name())

            if(m_position.PositionType()==POSITION_TYPE_BUY)
              {
               if(count_buys==1)

                  if(m_position.StopLoss()==0 || (m_position.StopLoss()> m_symbol.NormalizePrice(m_position.PriceOpen()-ExtNewStopLoss)))

                     if(!m_trade.PositionModify(m_position.Ticket(),m_symbol.NormalizePrice(m_position.PriceOpen()-ExtNewStopLoss),m_position.TakeProfit()))

                        Print("Modify BUY ",m_position.Ticket()," Position -> false. Result Retcode: ",m_trade.ResultRetcode(),", description of result: ",m_trade.ResultRetcodeDescription());
              }
            else
               if(m_position.PositionType()==POSITION_TYPE_SELL)

                  if(count_sells==1)

                     if(m_position.StopLoss()< m_symbol.NormalizePrice(m_position.PriceOpen()+ExtNewStopLoss))

                        if(!m_trade.PositionModify(m_position.Ticket(),m_symbol.NormalizePrice(m_position.PriceOpen()+ExtNewStopLoss),m_position.TakeProfit()))

                           Print("Modify SELL ",m_position.Ticket()," Position -> false. Result Retcode: ",m_trade.ResultRetcode(),", description of result: ",m_trade.ResultRetcodeDescription());

  }


//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
void testtrade()
  {
   int count_buys=0;
   double volume_buys=0.0;
   double volume_biggest_buys=0.0;
   double Profit_Buys=0.0;
   int count_sells=0;
   double volume_sells=0.0;
   double volume_biggest_sells=0.0;
   double Profit_Sells=0.0;
   CalculateAllPositions(count_buys,volume_buys,volume_biggest_buys,Profit_Buys,
                         count_sells,volume_sells,volume_biggest_sells,Profit_Sells);
   if(g)
      if(count_buys<1)
         if(m_trade.Buy(0.01,m_symbol.Name(),m_symbol.Ask(),0,0/*m_symbol.Ask()+ExtMinProfitRecoveryTrailingStop*/,"testtrade")) // CTrade::Buy -> "true"
            g=false;
// if(count_sells<1)
//    m_trade.Sell(0.01,m_symbol.Name(),m_symbol.Bid(),0,0/*m_symbol.Bid()-ExtMinProfitRecoveryTrailingStop*/,"testtrade"); // CTrade::Buy -> "true"

  }
//+------------------------------------------------------------------+
