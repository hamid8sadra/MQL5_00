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



//+------------------------------------------------------------------+
//| myCAppDialog Custom Class                                        |
//+------------------------------------------------------------------+
class myCAppDialog : public CWndContainer
  {
private:
   // GUI Elements for Buttons (Boolean Latches)
   CButton m_btn_start;
   CButton m_btn_close_all;
   CButton m_btn_close_on;
   CButton m_btn_trailing;
   CButton m_btn_dir_Up;
   
   // GUI Elements for Input/Output (Edit Fields)
   // Inputs
   CEdit   m_edit_slices;
   CEdit   m_edit_trailing_points;
   CEdit   m_edit_price[5]; // Array for price_0 to price_4
   CEdit   m_edit_lot;
   CEdit   m_edit_close_on_profit;
   // Outputs
   CLabel  m_label_profit_max;
   CLabel  m_label_profit_min;
   CLabel  m_label_profit_now;
   
public:
                     myCAppDialog(void);
                    ~myCAppDialog(void);
   //--- Initializer
   virtual bool      Create(const long chart_id,const string name,const int subwin,const int x1,const int y1,const int x2,const int y2);
   //--- Event Handlers
   virtual bool      OnEvent(const int id,const long &lparam,const double &dparam,const string &sparam);
   //--- Data Sync
   void              UpdateOutputValues(void);
   void              UpdateInputVariables(void);
   
private:
   //--- Helper for creating controls
   bool              CreateButtons(int &y);
   bool              CreateInputFields(int &y);
   bool              CreateOutputFields(int &y);
   
  };

//+------------------------------------------------------------------+
//| Dialog Constructor                                               |
//+------------------------------------------------------------------+
myCAppDialog::myCAppDialog(void) : CWndContainer()
  {
  }

//+------------------------------------------------------------------+
//| Dialog Destructor                                                |
//+------------------------------------------------------------------+
myCAppDialog::~myCAppDialog(void)
  {
  }

//+------------------------------------------------------------------+
//| Creates the main dialog window and all controls                  |
//+------------------------------------------------------------------+
bool myCAppDialog::Create(const long chart_id,const string name,const int subwin,const int x1,const int y1,const int x2,const int y2)
  {
   // 1. Create the main dialog window (CAppDialog inherits from CWndContainer)
   if(!CWndContainer.Create(chart_id, name, subwin, x1, y1, x2, y2))
     {
      return(false);
     }
     
   // Set the dialog caption
   CWndContainer.Caption("Trade Control Panel: " + name);
   
   // A starting Y-coordinate for placing controls
   int y = 20; 
   
   // 2. Create all groups of controls
   if(!CreateButtons(y))      return(false); // Buttons take ~100px
   if(!CreateInputFields(y))  return(false); // Inputs take another ~200px
   if(!CreateOutputFields(y)) return(false); // Outputs take remaining space

   // 3. Show the dialog
   CWndContainer::Movable(true);
   CWndContainer::IsVisible(true);
   return(true);
  }
  
//+------------------------------------------------------------------+
//| Helper: Create Buttons                                           |
//+------------------------------------------------------------------+
bool myCAppDialog::CreateButtons(int &y)
  {

   return(true);
  }

//+------------------------------------------------------------------+
//| Helper: Create Input Fields                                      |
//+------------------------------------------------------------------+
bool myCAppDialog::CreateInputFields(int &y)
  {

   
   return(true);
  }

//+------------------------------------------------------------------+
//| Helper: Create Output Fields (Labels)                            |
//+------------------------------------------------------------------+
bool myCAppDialog::CreateOutputFields(int &y)
  {

   return(true);
  }

//+------------------------------------------------------------------+
//| Event handler: process events from controls                      |
//+------------------------------------------------------------------+
bool myCAppDialog::OnEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
  {

   return(true);
  }
  
//+------------------------------------------------------------------+
//| Syncs Input variables from GUI controls                          |
//+------------------------------------------------------------------+
void myCAppDialog::UpdateInputVariables(void)
  {

   Print("GUI Input Update: start=",start,", slices=",slices,", profit_max=",profit_max);
  }
  
//+------------------------------------------------------------------+
//| Syncs Output variables to GUI controls                           |
//+------------------------------------------------------------------+
void myCAppDialog::UpdateOutputValues(void)
  {

  }

myCAppDialog *g_dialog = NULL;
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
   // 1. Create the root object for all controls
   g_dialog = new myCAppDialog();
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
   // ******************************************************************
   // * MAIN TRADING LOGIC GOES HERE *
   // * This is where you check the latching variables and execute     *
   // * trade actions. Update the flag variables as needed.            *
   // ******************************************************************
   
   // Example logic to update the flag variables (flags are not on the GUI)
   if(start)
     {
      // Assume a trading cycle is running...
      start_done = true; 
     }
     
   // Example: Simulate profit updates for the output fields
   profit_now = AccountInfoDouble(ACCOUNT_PROFIT);
   if(profit_now > profit_max) profit_max = profit_now;
   if(profit_now < profit_min || profit_min == 0) profit_min = profit_now;
  }

//+------------------------------------------------------------------+
//| Timer function for GUI updates                                   |
//+------------------------------------------------------------------+
void OnTimer()
  {
   if(g_dialog != NULL)
     {
      // Only update the output variables on the timer (every 1 sec)
      g_dialog.UpdateOutputValues();
     }
  }

//+------------------------------------------------------------------+
//| ChartEvent function - essential for GUI interaction              |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   // Pass all chart events to the GUI dialog for processing
   if(g_dialog != NULL)
     {
      g_dialog.OnEvent(id, lparam, dparam, sparam);
     }
  }
//+------------------------------------------------------------------+