//+------------------------------------------------------------------+
//|                                                     Controls.mq5 |
//|                             Copyright 2000-2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2000-2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#include <Controls/Dialog.mqh>

//+------------------------------------------------------------------+
//| Global Variables                                                 |
//+------------------------------------------------------------------+
CAppDialog MainPanel;

#define PANEL_LEFT (40)
#define PANEL_TOP (40)
#define PANEL_WIDHT (300)
#define PANEL_HEIGHT (200)
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
//--- create application dialog
   if(!MainPanel.Create(0,"Trade Control Panel",0,PANEL_LEFT,PANEL_TOP,PANEL_LEFT+PANEL_WIDHT,PANEL_TOP+PANEL_HEIGHT))
     return(INIT_FAILED);
//--- run application
   MainPanel.Run();
//--- succeed
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
//--- destroy dialog
   MainPanel.Destroy(reason);
  }
//+------------------------------------------------------------------+
//| Expert chart event function                                      |
//+------------------------------------------------------------------+
void OnChartEvent(const int id,         // event ID  
                  const long& lparam,   // event parameter of the long type
                  const double& dparam, // event parameter of the double type
                  const string& sparam) // event parameter of the string type
  {
   MainPanel.ChartEvent(id,lparam,dparam,sparam);
  }
//+------------------------------------------------------------------+
