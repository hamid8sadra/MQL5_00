//+------------------------------------------------------------------+
//|                                        TradeControlPanel-v04.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
/*
open multiple trades , 
add 2 line

*/


#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#include <Controls/Dialog.mqh>
#include <Controls/Button.mqh>
#include <Trade/Trade.mqh>

CAppDialog Panel;
CTrade trade;

CButton ButtonSelect;
CEdit   EditLotSize;
CButton ButtonStart;
CButton ButtonCloseAll;

#define PENEL_X (80)
#define PENEL_Y (20)
#define GAP (5)
#define Col (80)
#define Row (30)
#define BrTop (24)
#define BrEls (5)

int
    Col0 = GAP,
    Col1 = Col0 + Col+ GAP,
    Col2 = Col1 + Col+ GAP,
    Col3 = Col2 + Col+ GAP,
    Col4 = Col3 + Col+ GAP,
    Row0 = GAP;

bool
    start = false,
    closeAll = false,
    select = false,
    crossUp = false,
    crossDn = false;

double
    lot = 0,
    priceLock = 0;


//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
    Panel.Create(0,"Panel",0, PENEL_X, PENEL_Y, 
        PENEL_X + Col*4 + GAP*5 + BrEls*2,
        PENEL_Y + Row*1 + GAP*2 + BrTop + BrEls);
  
    ButtonSelect.Create(0,"ButtonSelect",0, Col0, Row0, Col0 + Col, Row0 + Row);
    ButtonSelect.Text("Select");
    ButtonSelect.Locking(true);
    
    EditLotSize.Create(0,"EditLotSize",0, Col1, Row0, Col1 + Col, Row0 + Row);
    EditLotSize.Text("0.1");
    EditLotSize.TextAlign(ALIGN_CENTER);

    ButtonStart.Create(0,"ButtonStart",0, Col2, Row0, Col2 + Col, Row0 + Row);
    ButtonStart.Text("Start");
    ButtonStart.Locking(true);

    ButtonCloseAll.Create(0,"ButtonCloseAll",0, Col3, Row0, Col3 + Col, Row0 + Row);
    ButtonCloseAll.Text("CloseAll");
    ButtonCloseAll.Locking(true);

    Panel.Add(ButtonSelect);
    Panel.Add(EditLotSize);
    Panel.Add(ButtonStart);
    Panel.Add(ButtonCloseAll);
    Panel.Run();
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
  Panel.Destroy(reason);
    long    chart_ID=0;
    string  name="priceLock";
    ObjectDelete(chart_ID,name);
  Comment("");
//--- destroy timer
   EventKillTimer();
   
  }
//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
//---
    CrossCheck();
    OpenTrade();
  }
//+------------------------------------------------------------------+
//| Timer function                                                   |
//+------------------------------------------------------------------+
void OnTimer()
  {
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
//---
   Panel.ChartEvent(id,lparam,dparam,sparam);
   
// Check if the event is a mouse click
    if (id == CHARTEVENT_CLICK && ButtonCloseAll.Pressed())
        if(ClosePositions(POSITION_TYPE_SELL) && ClosePositions(POSITION_TYPE_BUY))
            ButtonCloseAll.Pressed(false);


    if (id == CHARTEVENT_CLICK)
    {
        long x_pixel_value = lparam;
        long y_pixel_value = (long)dparam;

        datetime time_val;
        double price_val;
        int sub_window;
        
        bool cond1 = x_pixel_value > Panel.Left() && x_pixel_value < Panel.Right();
        bool cond2 = y_pixel_value > Panel.Top() && y_pixel_value < Panel.Bottom();
        
        if(!(cond1 && cond2) && ButtonSelect.Pressed())
        if (ChartXYToTimePrice(0, (int)x_pixel_value, (int)y_pixel_value, sub_window, time_val, price_val))
        {
             priceLock = price_val;
             DrowLine(price_val);
             ButtonSelect.Pressed(false);
        }
    }

}
//+------------------------------------------------------------------+
void DrowLine(double in_price_val){
    long    chart_ID=0;
    string  name="priceLock";
    ObjectDelete(chart_ID,name);
    ObjectCreate(chart_ID,name,OBJ_HLINE,0,0,in_price_val);
    ObjectSetInteger(chart_ID,name,OBJPROP_COLOR,clrRed); 
    ObjectSetInteger(chart_ID,name,OBJPROP_STYLE,STYLE_SOLID);
    ObjectSetInteger(chart_ID,name,OBJPROP_WIDTH,1);
    ObjectSetInteger(chart_ID,name,OBJPROP_BACK,false); 
    ObjectSetInteger(chart_ID,name,OBJPROP_SELECTABLE,true);
    ObjectSetInteger(chart_ID,name,OBJPROP_HIDDEN,false);
    ObjectSetInteger(chart_ID,name,OBJPROP_ZORDER,1); 
    ChartRedraw(chart_ID);
}
//+------------------------------------------------------------------+
void CrossCheck(){
    if(priceLock==0) return;
    static double lastBid = SymbolInfoDouble(_Symbol,SYMBOL_BID);
    static double lastAsk = SymbolInfoDouble(_Symbol,SYMBOL_ASK);
    double currentBid = SymbolInfoDouble(_Symbol,SYMBOL_BID);
    double currentAsk = SymbolInfoDouble(_Symbol,SYMBOL_ASK);
    
    static int counter = 0;
    
    if( (lastAsk >= priceLock && currentAsk < priceLock)||
        (lastAsk > priceLock && currentAsk <= priceLock)
        ) {crossDn = true; crossUp = false; counter++;}
        
    if( (lastBid <= priceLock && currentBid > priceLock) ||
        (lastBid < priceLock && currentBid >= priceLock)
        ) {crossUp = true; crossDn = false; counter++;}



//    if( (lastAsk > priceLock && currentAsk > priceLock)||
//        (lastAsk < priceLock && currentAsk < priceLock)
//        ) {crossDn = false;}
//        
//    if( (lastBid < priceLock && currentBid < priceLock) ||
//        (lastBid > priceLock && currentBid > priceLock)
//        ) {crossUp = false;}




    Comment(
    "\n",
    "\n",
    "\n",
    "\n",
    "\n",
    "\n LotSize: ",EditLotSize.Text(),
    "\n",
    "\n counter: ",counter,
    "\n",
    "\n crossUp: ",crossUp,
    "\n crossDn: ",crossDn,
    "");
    
    lastBid = SymbolInfoDouble(_Symbol,SYMBOL_BID);
    lastAsk = SymbolInfoDouble(_Symbol,SYMBOL_ASK);
}
//+------------------------------------------------------------------+
void OpenTrade(){
    if(!ButtonStart.Pressed())
        return;

    if(crossUp){
        if(!ClosePositions(POSITION_TYPE_SELL))
            return;
        if(OpenPositions(POSITION_TYPE_BUY))
            crossUp = false;
    }
    
    if(crossDn){
        if(!ClosePositions(POSITION_TYPE_BUY))
            return;
        if(OpenPositions(POSITION_TYPE_SELL))
            crossDn = false;
    }
}
//+------------------------------------------------------------------+
bool ClosePositions(ENUM_POSITION_TYPE inp_position_type)
{
    bool result = true;
    for (int i = PositionsTotal() - 1; i >= 0; i--)
    {
        ulong position_ticket = PositionGetTicket(i);

        if (PositionSelectByTicket(position_ticket))
        {
            string position_symbol = PositionGetString(POSITION_SYMBOL);
            if (position_symbol != _Symbol)
                continue;
            ENUM_POSITION_TYPE position_type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
            
            if (position_type == inp_position_type)
            {
                result = false;
                if (trade.PositionClose(position_ticket))
                {
                    result = true;
                }
            }
        }
    }
    return(result);
}

//+------------------------------------------------------------------+
bool OpenPositions(ENUM_POSITION_TYPE inp_position_type)
{
    double lot_size = StringToDouble(EditLotSize.Text());

    if(inp_position_type == POSITION_TYPE_BUY){
        printf("open buy");
        double entry_price = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
        if (trade.Buy(lot_size, _Symbol, entry_price, 0, 0, "Buy"))
        {
            if (trade.ResultRetcode() == TRADE_RETCODE_DONE)
                return true;
            else
                return false;
        }
        else
            return false;
    }
    if(inp_position_type == POSITION_TYPE_SELL){
        printf("open Sell");
        double entry_price = SymbolInfoDouble(_Symbol, SYMBOL_BID);
        if (trade.Sell(lot_size, _Symbol, entry_price, 0, 0, "Sell"))
        {
            if (trade.ResultRetcode() == TRADE_RETCODE_DONE)
                return true;
            else
                return false;
        }
        else
            return false;
    }
    return false;
}