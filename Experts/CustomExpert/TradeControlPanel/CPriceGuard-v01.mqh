//+------------------------------------------------------------------+
//|                                                  CPriceGuard.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property library
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#include <Trade/Trade.mqh>
//+------------------------------------------------------------------+
//| My function                                                      |
//+------------------------------------------------------------------+
// int MyCalculator(int value,int value2) export
//   {
//    return(value+value2);
//   }
//+------------------------------------------------------------------+
class CPriceGuard
{
private:

public:
    string m_symbol;
    double m_price;
    int m_price_state_pre;
    int m_price_state_now;
    int m_flip_dir;
    int m_positions_count;
    string m_name;
    int m_magic;
    double m_lot;
    ulong m_ticlet;
    color m_color;
    double m_profit_history;
    double m_profit_now;
    int m_flip_count;
    long m_chart_id;
    bool m_run;
    CTrade *m_trade;


    CPriceGuard(string inp_symbol, double inp_price, double inp_lot, color inp_color,long inp_chart_id)
    {
        m_symbol = inp_symbol;
        m_price = inp_price;
        m_price_state_pre = 0;
        m_price_state_now = 0;
        m_flip_dir = 0;
        m_positions_count = 0;
        m_name = m_symbol+(string)m_price;
        m_magic = (int)(m_price*100);
        m_lot = inp_lot;
        m_ticlet=0;
        m_color = inp_color;
        m_profit_history = 0;
        m_profit_now = 0;
        m_flip_count = 0;
        m_chart_id = inp_chart_id;
        m_trade = new CTrade;
        m_run = false;
        
        m_trade.SetExpertMagicNumber(m_magic);
        DrawLine();
        PrintFormat("CPriceGuard %s created magic: %d", m_name, m_magic);
    }
    ~CPriceGuard(){ClosePosition(); DeletLine(); delete m_trade;}
    //---
    void onTick();
    void onTimer();
    
    double ProfitNow();
    int FlipDir();
    int PositionsCount();
    bool Stop();
    bool Start(double inp_price, double inp_lot);
    
    int PriceState();
    bool OpenPosition(ENUM_POSITION_TYPE inp_position_type);
    bool ClosePosition();
    bool DrawLine();
    bool DeletLine();
    
};
//+------------------------------------------------------------------+

// Example usage (typically done in an Expert Advisor or Script):
/*
// In an EA's OnInit() or similar:
#include "PriceGuard.mqh"
CPriceGuard* guard = new CPriceGuard("EURUSD", 1.08500);

// In an EA's OnTick() or similar:
if (guard.IsPriceBelowCurrentBid())
{
    // The stored price has been broken/surpassed by the current market
    Print("PriceGuard triggered: Reference price is below current Bid!");
}
*/
//+------------------------------------------------------------------+
void CPriceGuard::onTick(void){
    if(!m_run){return;}
    
    ProfitNow();
    FlipDir();
    PositionsCount();
    //---
    if(m_flip_dir>0 && m_positions_count<0)
        if(!ClosePosition()){return;}
    if(m_flip_dir<0 && m_positions_count>0)
        if(!ClosePosition()){return;}
    if(m_flip_dir>0 && m_positions_count == 0)
        if(OpenPosition(POSITION_TYPE_BUY)){m_flip_dir=0;}
    if(m_flip_dir<0 && m_positions_count == 0)
        if(OpenPosition(POSITION_TYPE_SELL)){m_flip_dir=0;}
    
}
//+------------------------------------------------------------------+
void CPriceGuard::onTimer(void){
    
}
//+------------------------------------------------------------------+
bool CPriceGuard::Stop(void){
    if(!ClosePosition()){return false;}
        m_profit_history = 0;
        m_profit_now = 0;
        m_flip_count = 0;
        delete m_trade;
        m_run = false;
        DeletLine();
        PrintFormat("CPriceGuard %s stoped magic: %d", m_name, m_magic);
        
    return true;
}
//+------------------------------------------------------------------+
bool CPriceGuard::Start(double inp_price, double inp_lot){
        m_price = inp_price;
        m_price_state_pre = PriceState();
        m_price_state_now = PriceState();
        m_flip_dir = 0;
        m_positions_count = 0;
        m_name = m_symbol+(string)m_price;
        m_magic = (int)(m_price*100);
        m_lot = inp_lot;
        m_ticlet=0;
        m_profit_history = 0;
        m_profit_now = 0;
        m_flip_count = 0;
        m_trade = new CTrade;
        m_run = true;
        
        m_trade.SetExpertMagicNumber(m_magic);
        DrawLine();
        PrintFormat("CPriceGuard %s started magic: %d", m_name, m_magic);
    return true;
}
//+------------------------------------------------------------------+
int CPriceGuard::PriceState(void) {
   
    double current_bid = SymbolInfoDouble(m_symbol, SYMBOL_BID);
    double current_ask = SymbolInfoDouble(m_symbol, SYMBOL_ASK);
    
    if(current_ask < m_price) m_price_state_now = -1;
    if(current_bid > m_price) m_price_state_now = 1;
    
    return(m_price_state_now);
}
//+------------------------------------------------------------------+
int CPriceGuard::FlipDir(void) {

    PriceState();
    
    if(m_price_state_now == 1 && m_price_state_pre != 1){
        m_flip_dir = 1;
        m_flip_count ++;
    } else if (m_price_state_now == -1 && m_price_state_pre != -1){
        m_flip_dir = -1;
        m_flip_count ++;
    }
    
    m_price_state_pre = m_price_state_now;
    return(m_flip_dir);
}
//+------------------------------------------------------------------+
bool CPriceGuard::OpenPosition(ENUM_POSITION_TYPE inp_position_type) {
    
    if(inp_position_type == POSITION_TYPE_BUY){
        double entry_price = SymbolInfoDouble(m_symbol, SYMBOL_ASK);
        if (m_trade.Buy(m_lot, m_symbol, entry_price, 0, 0, m_name+"Buy"))
        {
            if (m_trade.ResultRetcode() == TRADE_RETCODE_DONE){
                string comment = m_name + "_Buy_"+(string)entry_price;
                printf(comment);
                return true;
            }
            else
                return false;
        }
        else
            return false;
    }
    
    if(inp_position_type == POSITION_TYPE_SELL){
        double entry_price = SymbolInfoDouble(m_symbol, SYMBOL_BID);
        if (m_trade.Sell(m_lot, m_symbol, entry_price, 0, 0, m_name+"Sell"))
        {
            if (m_trade.ResultRetcode() == TRADE_RETCODE_DONE){
                string comment = m_name + "_Sell_"+(string)entry_price;
                printf(comment);
                return true;
            }
            else
                return false;
        }
        else
            return false;
    }
    
return(false);
}
//+------------------------------------------------------------------+
int CPriceGuard::PositionsCount(void) {
    int m_buys = 0 ;
    int m_sells = 0 ;
    for (int i = PositionsTotal() - 1; i >= 0; i--){
        ulong position_ticket = PositionGetTicket(i);
        if (PositionSelectByTicket(position_ticket)){
            if(PositionGetString(POSITION_SYMBOL)==m_symbol)
                if(PositionGetInteger(POSITION_MAGIC) == m_magic){
                    if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY){m_buys++;}
                    if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL){m_sells--;}
                }
        }
    }
    if(m_buys!=0 && m_sells!=0) {ClosePosition();}
    m_positions_count = m_buys + m_sells;
    return(m_positions_count);
}
//+------------------------------------------------------------------+
bool CPriceGuard::ClosePosition() {
    bool m_result = false;
    
    for (int i = PositionsTotal() - 1; i >= 0; i--){
        ulong position_ticket = PositionGetTicket(i);
        if (PositionSelectByTicket(position_ticket)){
            if(PositionGetString(POSITION_SYMBOL)==m_symbol)
                if(PositionGetInteger(POSITION_MAGIC) == m_magic){
                    double temp_profit = PositionGetDouble(POSITION_PROFIT);
                    if(m_trade.PositionClose(position_ticket))
                    m_profit_history += temp_profit;
                }
        }
    }
    if(PositionsCount()==0){m_result =true;}
    return(m_result);
}
//+------------------------------------------------------------------+
bool CPriceGuard::DrawLine() {
    bool m_result = false;

    ObjectDelete(m_chart_id,m_name);
    if(ObjectCreate(m_chart_id,m_name,OBJ_HLINE,0,0,m_price)){m_result = true;}
    ObjectSetInteger(m_chart_id,m_name,OBJPROP_COLOR,m_color); 
    ObjectSetInteger(m_chart_id,m_name,OBJPROP_STYLE,STYLE_SOLID);
    ObjectSetInteger(m_chart_id,m_name,OBJPROP_WIDTH,1);
    ObjectSetInteger(m_chart_id,m_name,OBJPROP_BACK,false); 
    ObjectSetInteger(m_chart_id,m_name,OBJPROP_SELECTABLE,true);
    ObjectSetInteger(m_chart_id,m_name,OBJPROP_HIDDEN,false);
    ObjectSetInteger(m_chart_id,m_name,OBJPROP_ZORDER,1); 
    ChartRedraw(m_chart_id);
    
    return(m_result);
}
//+------------------------------------------------------------------+
bool CPriceGuard::DeletLine() {
    bool m_result = false;
    if(ObjectDelete(m_chart_id,m_name)){m_result = true;}
    if(ObjectFind(m_chart_id,m_name)<0){m_result = true;}
    return(m_result);
}
//+------------------------------------------------------------------+
double CPriceGuard::ProfitNow() {
    m_profit_now = 0;
    for (int i = PositionsTotal() - 1; i >= 0; i--){
        ulong position_ticket = PositionGetTicket(i);
        if (PositionSelectByTicket(position_ticket)){
            if(PositionGetString(POSITION_SYMBOL)==m_symbol)
                if(PositionGetInteger(POSITION_MAGIC) == m_magic){
                    m_profit_now += PositionGetDouble(POSITION_PROFIT);
                }
        }
    }
    return(m_profit_now);
}
