//+------------------------------------------------------------------+
//|                                        TradeControlPanel-v04.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#include "CMainPanel-v02.mqh"
//+------------------------------------------------------------------+
//| Global Variables                                                 |
//+------------------------------------------------------------------+
CMainPanel *MainPanel;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
    MainPanel = new CMainPanel;
//--- create application dialog
   if(!MainPanel.Create(0,_Symbol,0,_Symbol))
     return(INIT_FAILED);
//--- run application
   MainPanel.Run();
//--- create timer
   EventSetTimer(1);
//---
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
//--- destroy dialog
   MainPanel.Destructor();
   MainPanel.Destroy(reason);
//--- destroy timer
   EventKillTimer();
   delete MainPanel; // Added explicit deletion of the global object
  }
//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
    MainPanel.OnTickEvent();
//---
  }
//+------------------------------------------------------------------+
//| Timer function                                                   |
//+------------------------------------------------------------------+
void OnTimer()
  {
    MainPanel.OnTimerEvent();
//---
   
  }
//+------------------------------------------------------------------+
//| ChartEvent function                                              |
//+------------------------------------------------------------------+
void OnChartEvent(const int32_t id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
  {
   MainPanel.ChartEvent(id,lparam,dparam,sparam);
   MainPanel.OnClickEvent(id,lparam,dparam,sparam);
  }
//+------------------------------------------------------------------+
