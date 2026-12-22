//+------------------------------------------------------------------+
//|                                                         main.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#include "ConfigurationUI.mqh"
#include "FilterModule.mqh"
#include "LoggingNotification.mqh"
#include "Position_Management.mqh"
#include "RiskManagement.mqh"
#include "SignalGenerator.mqh"
#include "TradeExecution.mqh"
#include "MarketRegime.mqh"
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
//---
   RiskManagement_OnInit();
   Position_Management_OnInit();
   
      //--- loop symbol
      FilterModule_OnInit();
      MarketRegime_OnInit();
      SignalGenerator_OnInit();
      RiskManagement_OnInit();
      TradeExecution_OnInit();
      Position_Management_OnInit();
      //---
      
   ConfigurationUI_OnInit();
   LoggingNotification_OnInit();
   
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
//---
   ConfigurationUI_OnTick();
   FilterModule_OnTick();
   LoggingNotification_OnTick();
   Position_Management_OnTick();
   RiskManagement_OnTick();
   SignalGenerator_OnTick();
   TradeExecution_OnTick();
   MarketRegime_OnTick();
   
  }
//+------------------------------------------------------------------+
