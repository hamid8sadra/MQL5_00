//+------------------------------------------------------------------+
//|                                                CMainPanel-v01.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#include <Controls\Dialog.mqh>
#include <Controls\Button.mqh>
#include <Controls\Edit.mqh>
#include "CPriceGuard-v03.mqh"
//+------------------------------------------------------------------+
//| defines                                                          |
//+------------------------------------------------------------------+
//--- indents and gaps
#define PANEL_X (280)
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
    int             prev_lines;
    int             m_lines;
    int             m_gridx;
    int             m_gridy;

    int             m_row[];
    int             m_col[];
    color           m_palet[];
    
    string          m_symbol;

    CEdit           m_edit_lotSize;
    CButton         m_button_closeAll;
    
    CButton         m_button_select[];
    CButton         m_button_remove[];
    CPriceGuard     *m_priceGard[];
    
    long this_chart;
    string this_name;
    int this_subwin;
    
public:
                     CMainPanel(void){};
                    ~CMainPanel(void){};
   virtual bool      Create(const long chart,const string name,const int subwin, string inp_symbol);
   virtual bool      OnEvent(const int id,const long &lparam,const double &dparam,const string &sparam);
   //--- handlers of the dependent controls events
   void              OnClickEvent(const int id,const long &lparam,const double &dparam,const string &sparam);
   void              OnTickEvent(void);
   void              OnTimerEvent(void);
   void              Destructor(void);
protected:
   //--- create dependent controls
   bool              CreateEditLotSize(void);
   bool              CreateButtonCloseAll(void);
   
   bool              CreateButtonSelect(void);
   bool              CreateButtonRemove(void);
   bool              CreatePriceGard(void);
      
   
  };
//+------------------------------------------------------------------+
//| Event Handling                                                   |
//+------------------------------------------------------------------+
EVENT_MAP_BEGIN(CMainPanel)
EVENT_MAP_END(CAppDialog)
//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
void CMainPanel::Destructor(void)
  {
    for(int i=0; i<m_lines; i++){
        m_priceGard[i].Stop();
        m_priceGard[i].DeletLine();
        delete m_priceGard[i];
    }
  }
//+------------------------------------------------------------------+
//| Create                                                           |
//+------------------------------------------------------------------+
bool CMainPanel::Create(const long chart,const string name,const int subwin, string inp_symbol)
  {
    m_lines = 4;
    m_symbol = inp_symbol;
    prev_lines = 1;
    m_gridx = 2;
    m_gridy = m_lines + prev_lines;
    this_chart = chart;
    this_name = name;
    this_subwin = subwin;
    
    const color DistinguishableColors[8] = {
        0xFFE119,  // Bright Yellow
        0xF58231,  // Pumpkin Orange
        0x911EB4,  // Deep Purple
        0x3CB44B,  // Emerald Green
        0x4363D8,  // Royal Blue
        0xE6194B,  // Vibrant Red
        0x46F0F0,  // Cyan
        0x808000   // Olive
    };
    
    int x1, x2,y1, y2;
    x1 = PANEL_X;
    y1 = PANEL_Y;
    x2 = x1 + INDENT + CONTROLS_GAP + (BUTTON_WIDTH + CONTROLS_GAP)*m_gridx + INDENT;
    y2 = y1 + INDENT_TOP + CONTROLS_GAP + (BUTTON_HEIGHT + CONTROLS_GAP)*m_gridy + INDENT;

    ArrayResize(m_palet,8);
    ArrayCopy(m_palet,DistinguishableColors,0,0,WHOLE_ARRAY);
    ArrayResize(m_col,m_gridx);
    ArrayResize(m_row,m_gridy);
    ArrayResize(m_button_select,m_lines);
    ArrayResize(m_button_remove,m_lines);
    ArrayResize(m_priceGard,m_lines);
    for(int i=0; i<m_gridx; i++){m_col[i] = CONTROLS_GAP + (BUTTON_WIDTH + CONTROLS_GAP)*i;}
    for(int i=0; i<m_gridy; i++){m_row[i] = CONTROLS_GAP + (BUTTON_HEIGHT + CONTROLS_GAP)*i;}
    
    
   if(!CAppDialog::Create(chart,name,subwin,x1,y1,x2,y2))
      return(false);
   
//--- create dependent controls
   if(!CreateEditLotSize())
      return(false);
   if(!CreateButtonCloseAll())
      return(false);
      
   if(!CreateButtonSelect())
      return(false);
   if(!CreateButtonRemove())
      return(false);
   if(!CreatePriceGard())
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
   int x1= m_col[0];
   int y1= m_row[0];
   
   int x2= x1 + BUTTON_WIDTH;
   int y2= y1 + BUTTON_HEIGHT;
//--- create
   if(!m_edit_lotSize.Create(this_chart,m_name+"lotSize",this_subwin,x1,y1,x2,y2))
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
   int x1= m_col[1];
   int y1= m_row[0];
   
   int x2= x1 + BUTTON_WIDTH;
   int y2= y1 + BUTTON_HEIGHT;
//--- create
   if(!m_button_closeAll.Create(this_chart,m_name+"Close_All",this_subwin,x1,y1,x2,y2))
      return(false);
   m_button_closeAll.Text("Close All");
   m_button_closeAll.Locking(true);
   if(!Add(m_button_closeAll))
      return(false);
//--- succeed
   return(true);
  }
//+------------------------------------------------------------------+
//| Create the "Select []" button                                    |
//+------------------------------------------------------------------+
bool CMainPanel::CreateButtonSelect(void)
  {
  for(int i = 0; i<m_lines; i++){
    //--- coordinates
       int x1= m_col[0];
       int y1= m_row[i+prev_lines];
       
       int x2= x1 + BUTTON_WIDTH;
       int y2= y1 + BUTTON_HEIGHT;
    //--- create
       if(!m_button_select[i].Create(this_chart,m_name+"Select"+(string)i,this_subwin,x1,y1,x2,y2))
          return(false);
          
       m_button_select[i].Text("Select");
       m_button_select[i].Color(m_palet[i]);
       m_button_select[i].ColorBorder(m_palet[i]);
       m_button_select[i].ColorBackground(0xBFBFBF);
       m_button_select[i].Locking(true);
       
       if(!Add(m_button_select[i]))
          return(false);
  }
//--- succeed
   return(true);
  }
//+------------------------------------------------------------------+
//| Create the "Remove []" button                                     |
//+------------------------------------------------------------------+
bool CMainPanel::CreateButtonRemove(void)
  {
  for(int i = 0; i<m_lines; i++){
    //--- coordinates
       int x1= m_col[1];
       int y1= m_row[i+prev_lines];
       
       int x2= x1 + BUTTON_WIDTH;
       int y2= y1 + BUTTON_HEIGHT;
    //--- create
       if(!m_button_remove[i].Create(this_chart,m_name+"Close"+(string)i,this_subwin,x1,y1,x2,y2))
          return(false);
          
       m_button_remove[i].Text("Close");
       m_button_remove[i].Color(m_palet[i]);
       m_button_remove[i].ColorBorder(m_palet[i]);
       m_button_remove[i].ColorBackground(0x9F9F9F);
       m_button_remove[i].Locking(true);
       
       if(!Add(m_button_remove[i]))
          return(false);
  }
//--- succeed
   return(true);
  }

//+------------------------------------------------------------------+
//| Create "CreatePriceGard []" classes                              |
//+------------------------------------------------------------------+
bool CMainPanel::CreatePriceGard(void)
  {
  for(int i = 0; i<m_lines; i++){
    //--- create
        m_priceGard[i] = new CPriceGuard(m_symbol, 0, 0, m_palet[i], this_chart);
  }
//--- succeed
   return(true);
  }

//+------------------------------------------------------------------+
//| OnEvent                                                          |
//+------------------------------------------------------------------+
void CMainPanel::OnClickEvent(const int id,const long &lparam,const double &dparam,const string &sparam){
if (id == CHARTEVENT_CLICK)
{
    Comment("CHARTEVENT_CLICK");
//--- lot size
    static string lotsize_last = m_edit_lotSize.Text();
    string lotsize_now = m_edit_lotSize.Text();
    if(lotsize_last != lotsize_now){
        for(int i=0; i<m_lines; i++){
            m_priceGard[i].m_lot = (double)lotsize_now;
        }
    }

//--- m_button_closeAll
    if(m_button_closeAll.Pressed()){
        bool all_closed = true;
        for(int i=0; i<m_lines; i++){
            m_priceGard[i].ClosePosition();
        }
        for(int i=0; i<m_lines; i++){
            if(m_priceGard[i].PositionsCount()!=0)
                all_closed = false;
        }
        if(all_closed)
            m_button_closeAll.Pressed(false);
    }
    
//--- select
    for(int i=0; i<m_lines; i++){
        if(m_button_select[i].Pressed()){
        
            if(!m_priceGard[i].Stop()){continue;}
            if(m_priceGard[i].PositionsCount()!=0){continue;}
            
            bool cond1 = lparam > this.Left() && lparam < this.Right();
            bool cond2 = dparam > this.Top() && dparam < this.Bottom();
            if(!(cond1 && cond2)){
                datetime time_val;
                double price_val;
                if (ChartXYToTimePrice(this_chart, (int)lparam, (int)dparam, this_subwin, time_val, price_val)){
                    m_priceGard[i].Start(price_val, (double)m_edit_lotSize.Text());
                    m_button_select[i].Pressed(false);
                }
            }
        }
    }
//--- remove
    for(int i=0; i<m_lines; i++){
        if(m_button_remove[i].Pressed()){
            if(!m_priceGard[i].ClosePosition()){continue;}
            if(m_priceGard[i].PositionsCount()!=0){continue;}
            m_button_remove[i].Pressed(false);
        }
    }
    
//--- end
}

}
//+------------------------------------------------------------------+
//| On Tick                                                          |
//+------------------------------------------------------------------+
void CMainPanel::OnTickEvent(void){
    for(int i=0; i<m_lines; i++){
        m_priceGard[i].onTick();
    }
}
//+------------------------------------------------------------------+
//| On Timer                                                         |
//+------------------------------------------------------------------+
void CMainPanel::OnTimerEvent(void){
    for(int i=0; i<m_lines; i++){
        m_priceGard[i].onTimer();
    }
}



