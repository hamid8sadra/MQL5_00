//+------------------------------------------------------------------+
//|                                                   PanelManager.mq5 |
//|                                     Copyright 2025, MQL5 Developer |
//|                                                                 |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MQL5 Developer"
#property link      ""
#property version   "1.00"
#property strict

//--- Include the MQL5 Standard Library for GUI
#include <Controls\Dialogs\AppDialog.mqh>
#include <Controls\Button.mqh>
#include <Controls\Label.mqh>
#include <Arrays\ArrayObj.mqh>

//--- Unique control ID base for the entire application (must be > 0)
// Using 1000 ensures we avoid conflicts with system IDs
#define APP_ID_BASE 1000

//--- Control ID for the main "Add" button
#define BUTTON_ADD_ID (APP_ID_BASE + 1)

//--- Height and spacing constants for rows
#define ROW_HEIGHT    25
#define ROW_SPACING    3

//+------------------------------------------------------------------+
//| Class for a single sub-panel row (Label + 'X' Button)            |
//+------------------------------------------------------------------+
class CSubPanelRow : public CWindow
  {
private:
   CLabel    m_label;
   CButton   m_delete_btn;
   int       m_panel_number;

public:
                     CSubPanelRow(void);
                    ~CSubPanelRow(void);
   bool              Create(const long chart_id,const int id,const int sub_panel_num,const int x,const int y);
   void              Destroy(void);
   void              SetPanelNumber(const int num) { m_panel_number = num; }
   int               GetPanelNumber(void) const { return m_panel_number; }
   
   //--- Used by the parent to adjust position
   void              VMove(const int y_new) { CWindow::VMove(y_new); }
  };

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CSubPanelRow::CSubPanelRow(void)
  {
   m_panel_number = 0;
  }

//+------------------------------------------------------------------+
//| Destructor (called when the object is deleted)                   |
//+------------------------------------------------------------------+
CSubPanelRow::~CSubPanelRow(void)
  {
   Destroy();
  }

//+------------------------------------------------------------------+
//| Creates the row controls                                         |
//+------------------------------------------------------------------+
bool CSubPanelRow::Create(const long chart_id,const int id,const int sub_panel_num,const int x,const int y)
  {
   //--- Set the base properties for the CWindow container
   m_panel_number = sub_panel_num;
   Name("SubPanelRow_"+IntegerToString(id));
   Color(C'30',C'30',C'30'); // Dark background for contrast
   BackColor(C'30',C'30',C'30');
   BorderColor(C'50',C'50',C'50');
   Width(300); // Typical width for a row
   Height(ROW_HEIGHT);
   
   if(!CWindow::Create(chart_id,id,0,x,y,Width(),Height()))
      return false;

   //--- 1. Create the Label
   if(!m_label.Create(chart_id,id+1,Name()+"_Label",0,5,5,250,ROW_HEIGHT - 10))
      return false;
   m_label.Text("Sub Panel Number #" + IntegerToString(m_panel_number));
   m_label.Color(C'200',C'200',C'200'); // Light grey text
   m_label.Tooltip("This is panel " + IntegerToString(m_panel_number));

   //--- 2. Create the 'X' Button (Delete)
   if(!m_delete_btn.Create(chart_id,id+2,Name()+"_XBtn",0,Width()-30,5,25,ROW_HEIGHT - 10))
      return false;
   m_delete_btn.Text("X");
   m_delete_btn.Color(C'255',C'0',C'0'); // Red button
   m_delete_btn.Tooltip("Delete panel " + IntegerToString(m_panel_number));

   //--- Add controls to the row's CWindow container
   if(!Add(m_label)) return false;
   if(!Add(m_delete_btn)) return false;

   return true;
  }

//+------------------------------------------------------------------+
//| Explicitly destroys all controls in the panel                    |
//+------------------------------------------------------------------+
void CSubPanelRow::Destroy(void)
  {
   m_label.Destroy();
   m_delete_btn.Destroy();
   CWindow::Destroy(); // Destroy the container itself
  }

//+------------------------------------------------------------------+
//| Class for the main dialog (container)                            |
//+------------------------------------------------------------------+
class CMainPanel : public CAppDialog
  {
private:
   CButton      m_add_btn;
   CArrayObj    m_subpanels; // Array to hold CSubPanelRow objects
   int          m_next_panel_id; // Counter for unique control IDs
   int          m_panel_count;   // Counter for sub-panel numbers

public:
                     CMainPanel(void);
                    ~CMainPanel(void);
   bool              Create(const long chart_id,const int id);
   virtual bool      OnEvent(const int id,const long &lparam,const double &dparam,const string &sparam);

private:
   bool              CreateAddButton(void);
   bool              AddSubPanel(void);
   void              DeleteSubPanel(const int control_id);
   void              RedrawPanelLayout(void);
  };

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CMainPanel::CMainPanel(void) : m_next_panel_id(APP_ID_BASE + 100), m_panel_count(0)
  {
   //--- CArrayObj needs its elements sorted by ID for fast lookup
   m_subpanels.Sort();
  }

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CMainPanel::~CMainPanel(void)
  {
  }

//+------------------------------------------------------------------+
//| Main panel creation                                              |
//+------------------------------------------------------------------+
bool CMainPanel::Create(const long chart_id,const int id)
  {
   //--- Main Dialog properties
   Name("MainPanelDialog");
   Text("GUI Panel Manager");
   Color(C'40',C'40',C'40');
   BorderColor(C'70',C'70',C'70');
   Width(320); // Width to accommodate row width + padding
   Height(100); 

   if(!CAppDialog::Create(chart_id,id,0,50,50,Width(),Height()))
      return false;

   //--- Create the main "Add New Sub Panel" button
   if(!CreateAddButton())
      return false;

   //--- Add the button to the main panel
   if(!Add(m_add_btn))
      return false;

   return true;
  }

//+------------------------------------------------------------------+
//| Create the main Add button                                       |
//+------------------------------------------------------------------+
bool CMainPanel::CreateAddButton(void)
  {
   const int button_w = 280;
   const int button_h = 20;
   const int margin_x = (Width() - button_w) / 2;
   const int margin_y = 10;
   
   if(!m_add_btn.Create(ChartID(),BUTTON_ADD_ID,Name()+"_AddBtn",0,margin_x,margin_y,button_w,button_h))
      return false;
   
   m_add_btn.Text("Add New Sub Panel");
   m_add_btn.Color(C'0',C'150',C'0'); // Green button
   m_add_btn.Tooltip("Click to add a new panel row.");
   
   return true;
  }

//+------------------------------------------------------------------+
//| Event handler (for button clicks)                                |
//+------------------------------------------------------------------+
bool CMainPanel::OnEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
  {
   //--- 1. Check for the main "Add" button click
   if(id == CHARTEVENT_CLICK && (int)lparam == BUTTON_ADD_ID)
     {
      AddSubPanel();
      return true;
     }

   //--- 2. Check for an "X" button click (Delete button)
   // Delete buttons have IDs ending in +2 from the row's base ID
   if(id == CHARTEVENT_CLICK && (((int)lparam - 2) >= APP_ID_BASE + 100))
     {
      DeleteSubPanel((int)lparam);
      return true;
     }

   return CAppDialog::OnEvent(id,lparam,dparam,sparam);
  }

//+------------------------------------------------------------------+
//| Adds a new sub-panel row                                         |
//+------------------------------------------------------------------+
bool CMainPanel::AddSubPanel(void)
  {
   //--- Calculate the Y position for the new panel
   int y_pos = m_add_btn.Y() + m_add_btn.Height() + ROW_SPACING;
   
   // If there are existing panels, position below the last one
   if(m_subpanels.Total() > 0)
     {
      CSubPanelRow *last_row = (CSubPanelRow*)m_subpanels.At(m_subpanels.Total() - 1);
      if(CheckPointer(last_row) != POINTER_INVALID)
        {
         y_pos = last_row.Y() + last_row.Height() + ROW_SPACING;
        }
     }
     
   //--- Create the new row object
   CSubPanelRow *new_row = new CSubPanelRow();
   if(CheckPointer(new_row) == POINTER_INVALID)
      return false;
      
   m_panel_count++; // Increment the human-readable panel number
   
   //--- Create the controls within the row
   if(!new_row.Create(ChartID(), m_next_panel_id, m_panel_count, 10, y_pos))
     {
      delete new_row;
      return false;
     }
     
   //--- Add the new row object to the main dialog and the array
   if(!Add(new_row)) 
     {
      delete new_row;
      return false;
     }

   m_subpanels.Add(new_row);
   
   //--- Adjust the main dialog height
   Height(y_pos + new_row.Height() + ROW_SPACING);
   CAppDialog::VMove(Y()); // Forces the dialog to resize

   //--- Prepare the ID for the next panel
   m_next_panel_id += 10; // Use a gap of 10 to ensure label/button IDs are unique
   
   return true;
  }

//+------------------------------------------------------------------+
//| Deletes a sub-panel and removes it from the array                |
//+------------------------------------------------------------------+
void CMainPanel::DeleteSubPanel(const int control_id)
  {
   //--- The control_id is the 'X' button ID. The row's base ID is control_id - 2.
   const int row_base_id = control_id - 2;
   
   //--- Find the object in the array
   for(int i = 0; i < m_subpanels.Total(); i++)
     {
      CSubPanelRow *row = (CSubPanelRow*)m_subpanels.At(i);
      if(CheckPointer(row) != POINTER_INVALID && row.Id() == row_base_id)
        {
         // 1. Remove from the main dialog (important for control event cleanup)
         Del(row); 
         
         // 2. Remove from the array
         m_subpanels.Delete(i);
         
         // 3. Delete the object (calls its destructor and removes from chart)
         delete row;
         
         // 4. Reposition the remaining panels
         RedrawPanelLayout();
         
         return;
        }
     }
  }

//+------------------------------------------------------------------+
//| Repositions all remaining panels and adjusts dialog height       |
//+------------------------------------------------------------------+
void CMainPanel::RedrawPanelLayout(void)
  {
   int current_y = m_add_btn.Y() + m_add_btn.Height() + ROW_SPACING;

   //--- 1. Iterate through remaining panels and reposition
   for(int i = 0; i < m_subpanels.Total(); i++)
     {
      CSubPanelRow *row = (CSubPanelRow*)m_subpanels.At(i);
      if(CheckPointer(row) != POINTER_INVALID)
        {
         row.VMove(current_y); // Adjust Y position
         current_y += row.Height() + ROW_SPACING;
        }
     }
     
   //--- 2. Update the main dialog height
   Height(current_y + ROW_SPACING);
   CAppDialog::VMove(Y()); // Forces the dialog to resize
  }


//--- Global instance of the main panel
CMainPanel g_panel;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
   if(!g_panel.Create(ChartID(), 0)) // 0 is the default ID for the main dialog
     {
      Print("Failed to create main panel!");
      return(INIT_FAILED);
     }
     
   g_panel.Run(); // Make the panel visible and start listening for events
   
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   g_panel.Destroy();
  }

//+------------------------------------------------------------------+
//| ChartEvent function                                              |
//+------------------------------------------------------------------+
void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
  {
   g_panel.ChartEvent(id,lparam,dparam,sparam);
  }
//+------------------------------------------------------------------+