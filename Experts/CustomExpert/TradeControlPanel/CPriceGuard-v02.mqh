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
    m_price_state_now = 0;
    double current_bid = SymbolInfoDouble(m_symbol, SYMBOL_BID);
    double current_ask = SymbolInfoDouble(m_symbol, SYMBOL_ASK);
    
    if(current_ask < m_price) m_price_state_now = -1;
    if(current_bid > m_price) m_price_state_now = 1;
    
    return(m_price_state_now);
}
//+------------------------------------------------------------------+
int CPriceGuard::FlipDir(void) {

    PriceState();
    
    // Reset the flip direction indicator at the start of the function
    int current_flip_dir = 0; 
    
    if(m_price_state_now == 1 && m_price_state_pre != 1){
        current_flip_dir = 1;
        m_flip_count ++;
    } else if (m_price_state_now == -1 && m_price_state_pre != -1){
        current_flip_dir = -1;
        m_flip_count ++;
    }
    
    m_flip_dir = current_flip_dir; // Update the member variable
    m_price_state_pre = m_price_state_now;
    
    return(m_flip_dir); // Returns 1, -1, or 0 (if no flip)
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
int CPriceGuard::PositionsCount(void) 
{
    int m_buys = 0;
    int m_sells = 0;
    
    // 1. Count matching Buys and Sells separately
    for (int i = PositionsTotal() - 1; i >= 0; i--)
    {
        ulong position_ticket = PositionGetTicket(i);
        if (position_ticket == 0) continue; // Safety check
        
        if (PositionSelectByTicket(position_ticket))
        {
            if (PositionGetString(POSITION_SYMBOL) == m_symbol &&
                PositionGetInteger(POSITION_MAGIC) == m_magic)
            {
                if (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) { m_buys++; }
                // CRITICAL FIX: Increment sells
                else if (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL) { m_sells++; } 
            }
        }
    }
    
    // 2. Hedge Check: Close all positions if both buy and sell groups exist
    if (m_buys != 0 && m_sells != 0) 
    {
        // This closes all matching positions and flattens the exposure
        ClosePosition(); 
    }
    
    // 3. Calculate and return the NET Position Count (Directional Balance)
    // If you have 3 buys and 2 sells, m_positions_count = 1 (net long)
    m_positions_count = m_buys - m_sells;
    
    return(m_positions_count);
}
//+------------------------------------------------------------------+
bool CPriceGuard::ClosePosition() 
{
    // Initialize to false. Will be set to true if ANY targeted position is successfully closed.
    bool m_result = false; 
    
    // Iterate from the end to the start (safer when closing multiple positions)
    for (int i = PositionsTotal() - 1; i >= 0; i--)
    {
        // 1. Get the ticket and check for success
        ulong position_ticket = PositionGetTicket(i);
        if (position_ticket == 0) // PositionGetTicket returns 0 on error
        {
            Print("Error retrieving position ticket at index: ", i);
            continue; // Skip to the next position
        }

        // 2. Select the position by ticket (this is more reliable than index)
        if (PositionSelectByTicket(position_ticket))
        {
            // 3. Check Symbol and Magic Number
            if (PositionGetString(POSITION_SYMBOL) == m_symbol)
            {
                if (PositionGetInteger(POSITION_MAGIC) == m_magic)
                {
                    double temp_profit = PositionGetDouble(POSITION_PROFIT);
                    
                    // 4. Close the position and check the result
                    if (m_trade.PositionClose(position_ticket))
                    {
                        // Set the result to true: a close operation was successfully sent
                        m_result = true; 
                        
                        // Update profit history *only* if the trade was successful
                        // Note: A more robust way is to check the deal history later.
                        m_profit_history += temp_profit;
                        
                        // Break the loop if you only intend to close one position at a time
                        // If the goal is to close ALL matching positions, remove the break.
                        // break; 
                    }
                    else
                    {
                        // Log failure to send the close request
                        PrintFormat("Error closing position #%I64u, Error: %d", 
                                    position_ticket, m_trade.ResultRetcode());
                    }
                }
            }
        }
    }
    
    // The final check PositionsCount() is redundant and incorrect for determining function success.
    // The function's success should be based on the trade operation itself.
    return(m_result);
}
//+------------------------------------------------------------------+
bool CPriceGuard::DrawLine() {

    ObjectDelete(m_chart_id, m_name); 
    bool m_result = ObjectCreate(m_chart_id, m_name, OBJ_HLINE, 0, 0, m_price);
    
    if (m_result) {
        ObjectSetInteger(m_chart_id, m_name, OBJPROP_COLOR, m_color);    
        ObjectSetInteger(m_chart_id, m_name, OBJPROP_STYLE, STYLE_SOLID);
        ObjectSetInteger(m_chart_id, m_name, OBJPROP_WIDTH, 1);
        ObjectSetInteger(m_chart_id, m_name, OBJPROP_BACK, false);    
        ObjectSetInteger(m_chart_id, m_name, OBJPROP_SELECTABLE, true);
        ObjectSetInteger(m_chart_id, m_name, OBJPROP_HIDDEN, false);
        ObjectSetInteger(m_chart_id, m_name, OBJPROP_ZORDER, 1);    
        
        ChartRedraw(m_chart_id);
    }
    
    return(m_result);
}
//+------------------------------------------------------------------+
bool CPriceGuard::DeletLine() {
    // Attempt deletion
    ObjectDelete(m_chart_id, m_name);
    
    // Return true if the object is NOT found (i.e., it is gone)
    return (ObjectFind(m_chart_id, m_name) < 0);
}
//+------------------------------------------------------------------+
double CPriceGuard::ProfitNow() {
    m_profit_now = 0.0; // Use 0.0 for double initialization
    
    // Iterate from the latest to the oldest position
    for (int i = PositionsTotal() - 1; i >= 0; i--) {
        
        // 1. Get the ticket and check for success
        ulong position_ticket = PositionGetTicket(i);
        if (position_ticket == 0) {
            continue; // Skip if ticket retrieval fails (uncommon, but safe)
        }
        
        // 2. Select the position by ticket
        if (PositionSelectByTicket(position_ticket)) {
            
            // 3. Filter by Symbol and Magic Number
            if (PositionGetString(POSITION_SYMBOL) == m_symbol &&
                PositionGetInteger(POSITION_MAGIC) == m_magic) {
                
                // 4. Accumulate the current floating profit/loss
                m_profit_now += PositionGetDouble(POSITION_PROFIT);
            }
        }
    }
    
    return(m_profit_now);
}