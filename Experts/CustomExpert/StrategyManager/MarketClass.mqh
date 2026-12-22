//+------------------------------------------------------------------+
//|                                               SignalClass_MA.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#include "Common.mqh"
//---
class SignalClass_MA{
   private:
      string               symbol;
      double               points;
      double               digits;
      int                  magic;
      string               name;
      ENUM_TIMEFRAMES      timeframe;
      bool                 showIndicator;
      int                  maPeriod;
      int                  maHandle;
      StatusEnum           status;

      //---
      SignalStruct         signal;
      bool                 logic(int inp_bar);
      bool                 logic();
   public:
      void SignalClass_MA();
      void ~SignalClass_MA();
      SignalStruct init(
         string               inp_name,
         string               inp_symbol,
         double               inp_points,
         double               inp_digits,
         int                  inp_magic,
         ENUM_TIMEFRAMES      inp_timeframe,
         bool                 inp_showIndicator,
         int                  inp_maPeriod
         );
      SignalStruct   Check(int inp_bar, bool showComment);
      SignalStruct   Check(bool showComment);
      bool   Check(int inp_bar, int inp_size, SignalStruct &signalArrey[], bool showComment);
      void                 comment();
};
//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
SignalClass_MA::SignalClass_MA(void) : symbol(""),
                                     points(-1),
                                     digits(-1),
                                     magic(-1),
                                     name(__FUNCTION__),
                                     timeframe(-1),
                                     showIndicator(false),
                                     maPeriod(0),
                                     maHandle(INVALID_HANDLE)
  {
  }
//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
SignalClass_MA::~SignalClass_MA(void)
  {
  }

//+------------------------------------------------------------------+
//|   init                                                           |
//+------------------------------------------------------------------+
SignalStruct SignalClass_MA::init(
         string               inp_name,
         string               inp_symbol,
         double               inp_points,
         double               inp_digits,
         int                  inp_magic,
         ENUM_TIMEFRAMES      inp_timeframe,
         bool                 inp_showIndicator,
         int                  inp_maPeriod
         ){
   symbol         = inp_symbol;
   points         = inp_points;
   digits         = inp_digits;
   magic          = inp_magic;
   name           = inp_name;
   timeframe      = inp_timeframe;
   if(inp_timeframe == PERIOD_CURRENT)
      timeframe   = Period();
   showIndicator  = inp_showIndicator;
   maPeriod = inp_maPeriod;
   maHandle = iMA(symbol,timeframe,maPeriod,0,MODE_EMA,PRICE_CLOSE);
   //---
   signal.symbol     = symbol;
   signal.points     = points;
   signal.digits     = digits;
   signal.magic      = magic;
   signal.name       = name;
   signal.timeframe  = timeframe;
return (signal);
};

//+------------------------------------------------------------------+
//|   Check                                                          |
//+------------------------------------------------------------------+
SignalStruct SignalClass_MA::Check(int inp_bar, bool showComment){
   //---
   int bar = iBars(symbol,timeframe)-inp_bar;
   //---
   static int lastBar = -1;
   if(lastBar == bar)
      return(signal);
   lastBar = bar;
   //---
   signal.time       = iTime(symbol,timeframe,inp_bar);
   signal.bar        = bar;
   //---
   signal.openBuy    = false;
   signal.closBuy    = false;
   signal.openSel    = false;
   signal.closSel    = false;
   signal.sl         = 0.0;
   signal.tp         = 0.0;
   signal.status  = noSignal;
   //---
   if(logic(inp_bar))
      signal.status  = newSignal;
   if(showComment)
      comment();
return(signal);
};
//+------------------------------------------------------------------+
//|   Check                                                          |
//+------------------------------------------------------------------+
SignalStruct SignalClass_MA::Check(bool showComment){
   //---
   signal.time       = TimeCurrent();
   signal.bar        = iBars(symbol,timeframe);
   //---
   signal.openBuy    = false;
   signal.closBuy    = false;
   signal.openSel    = false;
   signal.closSel    = false;
   signal.sl         = 0.0;
   signal.tp         = 0.0;
   signal.status  = noSignal;
   //---
   if(logic())
      signal.status  = newSignal;
   if(showComment)
      comment();
return(signal);
};
//+------------------------------------------------------------------+
//|   Check                                                          |
//+------------------------------------------------------------------+
bool SignalClass_MA::Check(int inp_bar, int inp_size, SignalStruct &signalArrey[], bool showComment){
   //---
   if(inp_bar<0 || inp_size <1)
      return(false);
   //---
   int barStart = inp_bar + inp_size;
   ArrayResize(signalArrey,inp_size,0);
   for(int i=0; i<inp_size; i++)
      signalArrey[i] = Check(barStart +i, false);
   ArraySetAsSeries(signalArrey,true);
   //---
   if(showComment){
      string comment = "";
      for(int i=0; i<MathMin(inp_size,30); i++)
         comment += "\nopenBuy["+(string)i+"]: "+(string)signalArrey[i].openBuy;
      Comment(comment);
   }
return(true);
};

//+------------------------------------------------------------------+
//|   logic                                                          |
//+------------------------------------------------------------------+
bool SignalClass_MA::logic(int inp_bar){
   double maBuffer[];
   ArraySetAsSeries(maBuffer,true);
   CopyBuffer(maHandle,0,inp_bar,1,maBuffer);
   //---
   double priceBuy = iClose(symbol,timeframe,inp_bar) - iSpread(symbol,timeframe,inp_bar)*points;
   double priceSel = iClose(symbol,timeframe,inp_bar) + iSpread(symbol,timeframe,inp_bar)*points;

   if(priceBuy >= maBuffer[0]){
      signal.closBuy = true;
      signal.openSel = true;
      return(true);
   }
   else
   if(priceSel <= maBuffer[0]){
      signal.openBuy = true;
      signal.closSel = true;
      return(true);
   }
return(false);
};
//+------------------------------------------------------------------+
//|   logic                                                          |
//+------------------------------------------------------------------+
bool SignalClass_MA::logic(){
   double maBuffer[];
   ArraySetAsSeries(maBuffer,true);
   CopyBuffer(maHandle,0,1,1,maBuffer);
   //---
   double priceBuy = SymbolInfoDouble(symbol,SYMBOL_ASK);
   double priceSel = SymbolInfoDouble(symbol,SYMBOL_BID);

   if(priceBuy >= maBuffer[0]){
      signal.closBuy = true;
      signal.openSel = true;
      return(true);
   }
   else
   if(priceSel <= maBuffer[0]){
      signal.openBuy = true;
      signal.closSel = true;
      return(true);
   }
return(false);
};
//+------------------------------------------------------------------+
//|   comment                                                        |
//+------------------------------------------------------------------+
void SignalClass_MA::comment(void){
   
   Comment(
   //"\nsymbol: " ,     signal.symbol,
   //"\npoints: " ,     signal.points,
   //"\ndigits: " ,     signal.digits,
   //"\nmagic: " ,      signal.magic,
   //"\nname: " ,       signal.name,
   //"\ntimeframe: " ,  StringSubstr(EnumToString(signal.timeframe), 7),
   "\ntime: " ,       signal.time,
   "\nbar: " ,        signal.bar,

   "\nopenBuy: " ,    signal.openBuy,
   //"\nclosBuy: " ,    signal.closBuy,
   "\nopenSel: " ,    signal.openSel,
   //"\nclosSel: " ,    signal.closSel,
   //"\nsl: " ,         signal.sl,
   //"\ntp: " ,         signal.tp,

   //"\naccepted: " ,   signal.accepted,
   //"\nrejected: " ,   signal.rejected,
   
   "");
};
