//+------------------------------------------------------------------+
//|                                                CMainPanel-v01.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#include <Controls\Dialog.mqh>
#include <Controls\Button.mqh>
#include <Controls\Edit.mqh>
#include "CPriceGuard.mqh"
//+------------------------------------------------------------------+
//| defines                                                          |
//+------------------------------------------------------------------+
//--- indents and gaps
#define PANEL_X (80)
#define PANEL_Y (20)
#define CONTROLS_GAP (5)
#define INDENT_TOP (24)
#define INDENT (5)
//--- for buttons
#define BUTTON_WIDTH                        (80)     // size by X coordinate
#define BUTTON_HEIGHT                       (30)      // size by Y coordinate
//+------------------------------------------------------------------+
//| Class CMainPanel                                            |
//| Usage: main dialog of the Controls application                   |
//+------------------------------------------------------------------+
class CMainPanel : public CAppDialog
  {
private:
    CEdit           m_edit_lotSize;
    CButton         m_button_closeAll;
    
    CButton         m_button_select1;
    CButton         m_button_remove1;
    CPriceGuard     *m_priceGard1;
    
    CButton         m_button_select2;
    CButton         m_button_remove2;
    CPriceGuard     *m_priceGard2;
    
    long this_chart;
    string this_name;
    int this_subwin;
public:
                     CMainPanel(void){};
                    ~CMainPanel(void){};
   virtual bool      Create(const long chart,const string name,const int subwin);
   virtual bool      OnEvent(const int id,const long &lparam,const double &dparam,const string &sparam);
protected:
   //--- create dependent controls
   bool              CreateEditLotSize(void);
   bool              CreateButtonCloseAll(void);
   
   bool              CreateButtonSelect1(void);
   bool              CreateButtonRemove1(void);
   
   bool              CreateButtonSelect2(void);
   bool              CreateButtonRemove2(void);
   
   //--- handlers of the dependent controls events
   void              OnChangeEditLotSize(void);
   void              OnClickButtonCloseAll(void);
   
   void              OnClickButtonSelect1(void);
   void              OnClickButtonRemove1(void);
   
   void              OnClickButtonSelect2(void);
   void              OnClickButtonRemove2(void);
   
  };
//+------------------------------------------------------------------+
//| Event Handling                                                   |
//+------------------------------------------------------------------+
EVENT_MAP_BEGIN(CMainPanel)
   ON_EVENT(ON_CHANGE,m_edit_lotSize,OnChangeEditLotSize)
   ON_EVENT(ON_CLICK,m_button_closeAll,OnClickButtonCloseAll)
   
   ON_EVENT(ON_CLICK,m_button_select1,OnClickButtonSelect1)
   ON_EVENT(ON_CLICK,m_button_remove1,OnClickButtonRemove1)
   
   ON_EVENT(ON_CLICK,m_button_select2,OnClickButtonSelect2)
   ON_EVENT(ON_CLICK,m_button_remove2,OnClickButtonRemove2)
   
EVENT_MAP_END(CAppDialog)
//+------------------------------------------------------------------+
//| Create                                                           |
//+------------------------------------------------------------------+
bool CMainPanel::Create(const long chart,const string name,const int subwin)
  {
    this_chart = chart;
    this_name = name;
    this_subwin = subwin;
    
    int x1, x2,y1, y2;
    x1 = PANEL_X;
    y1 = PANEL_Y;
    x2 = x1 + INDENT + CONTROLS_GAP + BUTTON_WIDTH + CONTROLS_GAP + BUTTON_WIDTH + CONTROLS_GAP + INDENT;
    y2 = y1 + INDENT_TOP + CONTROLS_GAP + BUTTON_HEIGHT + CONTROLS_GAP + BUTTON_HEIGHT + CONTROLS_GAP + BUTTON_HEIGHT + CONTROLS_GAP + INDENT;
   if(!CAppDialog::Create(chart,name,subwin,x1,y1,x2,y2))
      return(false);
//--- create dependent controls
   if(!CreateEditLotSize())
      return(false);
   if(!CreateButtonCloseAll())
      return(false);
      
   if(!CreateButtonSelect1())
      return(false);
   if(!CreateButtonRemove1())
      return(false);
      
   if(!CreateButtonSelect2())
      return(false);
   if(!CreateButtonRemove2())
      return(false);
      
//--- succeed
   return(true);
  }
//+------------------------------------------------------------------+
//| Create the "lotSize" input                                       |
//+------------------------------------------------------------------+
bool CMainPanel::CreateEditLotSize(void)
  {
//--- coordinates
   int x1= CONTROLS_GAP;
   int y1= CONTROLS_GAP;
   
   int x2= CONTROLS_GAP + BUTTON_WIDTH;
   int y2= CONTROLS_GAP + BUTTON_HEIGHT;
//--- create
   if(!m_edit_lotSize.Create(m_chart_id,m_name+"lotSize",m_subwin,x1,y1,x2,y2))
      return(false);
   if(!m_edit_lotSize.Text("0.01"))
      return(false);
   if(!m_edit_lotSize.TextAlign(ALIGN_CENTER))
      return(false);
   if(!Add(m_edit_lotSize))
      return(false);
//--- succeed
   return(true);
  }
//+------------------------------------------------------------------+
//| Create the "CloseAll" button                                     |
//+------------------------------------------------------------------+
bool CMainPanel::CreateButtonCloseAll(void)
  {
//--- coordinates
   int x1= CONTROLS_GAP + BUTTON_WIDTH + CONTROLS_GAP;
   int y1= CONTROLS_GAP;
   
   int x2= CONTROLS_GAP + BUTTON_WIDTH + CONTROLS_GAP + BUTTON_WIDTH;
   int y2= CONTROLS_GAP + BUTTON_HEIGHT;
//--- create
   if(!m_button_closeAll.Create(m_chart_id,m_name+"Close_All",m_subwin,x1,y1,x2,y2))
      return(false);
   if(!m_button_closeAll.Text("Close All"))
      return(false);
   if(!Add(m_button_closeAll))
      return(false);
//--- succeed
   return(true);
  }
//+------------------------------------------------------------------+
//| Create the "Select 1" button                                     |
//+------------------------------------------------------------------+
bool CMainPanel::CreateButtonSelect1(void)
  {
//--- coordinates
   int x1= CONTROLS_GAP;
   int y1= CONTROLS_GAP + BUTTON_HEIGHT + CONTROLS_GAP;
   
   int x2= CONTROLS_GAP + BUTTON_WIDTH;
   int y2= CONTROLS_GAP + BUTTON_HEIGHT + CONTROLS_GAP + BUTTON_HEIGHT;
//--- create
   if(!m_button_select1.Create(m_chart_id,m_name+"Select1",m_subwin,x1,y1,x2,y2))
      return(false);
   if(!m_button_select1.Text("Select"))
      return(false);
   if(!Add(m_button_select1))
      return(false);
//--- succeed
   return(true);
  }
//+------------------------------------------------------------------+
//| Create the "Remove 1" button                                     |
//+------------------------------------------------------------------+
bool CMainPanel::CreateButtonRemove1(void)
  {
//--- coordinates
   int x1= CONTROLS_GAP + BUTTON_WIDTH + CONTROLS_GAP;
   int y1= CONTROLS_GAP + BUTTON_HEIGHT + CONTROLS_GAP;
   
   int x2= CONTROLS_GAP + BUTTON_WIDTH + CONTROLS_GAP + BUTTON_WIDTH;
   int y2= CONTROLS_GAP + BUTTON_HEIGHT + CONTROLS_GAP + BUTTON_HEIGHT;
//--- create
   if(!m_button_remove1.Create(m_chart_id,m_name+"Remove1",m_subwin,x1,y1,x2,y2))
      return(false);
   if(!m_button_remove1.Text("Remove"))
      return(false);
   if(!Add(m_button_remove1))
      return(false);
//--- succeed
   return(true);
  }
//+------------------------------------------------------------------+
//| Create the "Select 2" button                                     |
//+------------------------------------------------------------------+
bool CMainPanel::CreateButtonSelect2(void)
  {
//--- coordinates
   int x1= CONTROLS_GAP;
   int y1= CONTROLS_GAP + BUTTON_HEIGHT + CONTROLS_GAP + BUTTON_HEIGHT + CONTROLS_GAP;
   
   int x2= CONTROLS_GAP + BUTTON_WIDTH;
   int y2= CONTROLS_GAP + BUTTON_HEIGHT + CONTROLS_GAP + BUTTON_HEIGHT + BUTTON_HEIGHT + CONTROLS_GAP;
//--- create
   if(!m_button_select2.Create(m_chart_id,m_name+"Select2",m_subwin,x1,y1,x2,y2))
      return(false);
   if(!m_button_select2.Text("Select"))
      return(false);
   if(!Add(m_button_select2))
      return(false);
//--- succeed
   return(true);
  }
//+------------------------------------------------------------------+
//| Create the "Remove 2" button                                     |
//+------------------------------------------------------------------+
bool CMainPanel::CreateButtonRemove2(void)
  {
//--- coordinates
   int x1= CONTROLS_GAP + BUTTON_WIDTH + CONTROLS_GAP;
   int y1= CONTROLS_GAP + BUTTON_HEIGHT + CONTROLS_GAP + BUTTON_HEIGHT + CONTROLS_GAP;
   
   int x2= CONTROLS_GAP + BUTTON_WIDTH + CONTROLS_GAP + BUTTON_WIDTH;
   int y2= CONTROLS_GAP + BUTTON_HEIGHT + CONTROLS_GAP + BUTTON_HEIGHT + BUTTON_HEIGHT + CONTROLS_GAP;
//--- create
   if(!m_button_remove2.Create(m_chart_id,m_name+"Remove2",m_subwin,x1,y1,x2,y2))
      return(false);
   if(!m_button_remove2.Text("Remove"))
      return(false);
   if(!Add(m_button_remove2))
      return(false);
//--- succeed
   return(true);
  }
//+------------------------------------------------------------------+
//| Event handler                                                    |
//+------------------------------------------------------------------+
void CMainPanel::OnChangeEditLotSize(void)
  {
   
  }
//+------------------------------------------------------------------+
//| Event handler                                                    |
//+------------------------------------------------------------------+
void CMainPanel::OnClickButtonCloseAll(void)
  {
   
  }
//+------------------------------------------------------------------+
//| Event handler                                                    |
//+------------------------------------------------------------------+
void CMainPanel::OnClickButtonSelect1(void)
  {
   
  }
//+------------------------------------------------------------------+
//| Event handler                                                    |
//+------------------------------------------------------------------+
void CMainPanel::OnClickButtonRemove1(void)
  {
   
  }
//+------------------------------------------------------------------+
//| Event handler                                                    |
//+------------------------------------------------------------------+
void CMainPanel::OnClickButtonSelect2(void)
  {
   
  }
//+------------------------------------------------------------------+
//| Event handler                                                    |
//+------------------------------------------------------------------+
void CMainPanel::OnClickButtonRemove2(void)
  {
   
  }





