//+------------------------------------------------------------------+
//|                                        TradeControlPanel-v01.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"

#include <Controls\Dialog.mqh>
#include <Controls\Button.mqh>
#include <Controls\Edit.mqh>
#include <Controls\Label.mqh>
#include <Controls\CheckBox.mqh>

//--- Unique ID for the dialog
#define DIALOG_ID 1000

//+------------------------------------------------------------------+
//| GLOBAL VARIABLES (The Utility's State)                           |
//+------------------------------------------------------------------+
// BOOL Variables (Buttons/Flags)
bool start              = false; // button latch
bool start_done         = false; // flag
bool close_all          = false; // button latch
bool close_all_done     = false; // flag, unlatch 'start','close_on','trailing','close_all'
bool close_on           = false; // button latch
bool close_on_done      = false; // flag, unlatch 'start','close_on','trailing','close_all'
bool trailing           = false; // button latch
bool dir_Up             = false; // button latch

// INT Variables (Input)
int slices              = 0; // input text field
int trailing_points     = 0; // input text field

// DOUBLE Variables (Input/Output)
double price_0          = 0; // input text field
double price_1          = 0; // input text field
double price_2          = 0; // input text field
double price_3          = 0; // input text field
double price_4          = 0; // input text field
double lot              = 0; // input text field
double close_on_profit  = 0; // input text field
double profit_max       = 0; // output text field (display)
double profit_min       = 0; // output text field (display)
double profit_now       = 0; // output text field (display)

// Global GUI object

CDialog *g_dialog = NULL;


//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
   // 1. Create the root object for all controls
   g_dialog = new CDialog();
   if(g_dialog == NULL)
     {
      Print("Error: Failed to create CAppDialog object!");
      return(INIT_FAILED);
     }
     
   // 2. Determine initial window size/position
   int x = (int)(ChartGetInteger(0,CHART_WIDTH_IN_PIXELS) * 0.1);
   int y = (int)(ChartGetInteger(0,CHART_HEIGHT_IN_PIXELS) * 0.1);
   int w = 500;
   int h = 400; // Adjusted for all controls
   string name = (string)(_Symbol);
     
   // 3. Create and show the dialog
   if(!g_dialog.Create(0,name,0,x,y,x+w,y+h))
     {
      Print("Error: Failed to create the GUI dialog!");
      delete g_dialog;
      g_dialog = NULL;
      return(INIT_FAILED);
     }
     
   // Set a timer for periodic updates (e.g., profit values)
   EventSetTimer(1);
   
   
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   
   // Clean up the GUI object
   if(g_dialog != NULL)
     {
      delete g_dialog;
      g_dialog = NULL;
     }
  }

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
    if(profit_min==0) profit_min = profit_now;
    profit_min = MathMin(profit_min,profit_now);
    profit_max = MathMax(profit_max,profit_now);
  }

//+------------------------------------------------------------------+
//| Timer function for GUI updates                                   |
//+------------------------------------------------------------------+
void OnTimer()
  {

  }

//+------------------------------------------------------------------+
//| ChartEvent function - essential for GUI interaction              |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {

  }
//+------------------------------------------------------------------+