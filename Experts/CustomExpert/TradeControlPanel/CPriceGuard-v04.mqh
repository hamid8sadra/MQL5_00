//+------------------------------------------------------------------+
//|                                                  CPriceGuard.mq4 |
//|                             MQL4 conversion of MQL5 CPriceGuard  |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property library
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
// Note: We remove #include <Trade/Trade.mqh> as CTrade is MQL5 only.

//+------------------------------------------------------------------+
//| MQL4 Class Definition                                            |
//+------------------------------------------------------------------+
class CPriceGuard
{
private:
    // Helper to get the correct price for OrderSend
    double GetOrderPrice(int cmd) const;
    // Helper to normalize price (MQL4 utility)
    double NormalizePrice(double price) const;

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
    ulong m_ticlet; // In MQL4, this is an 'int' for ticket, but 'ulong' (long) is compatible.
    color m_color;
    double m_profit_history;
    double m_profit_now;
    int m_flip_count;
    long m_chart_id; // In MQL4 object functions, chart ID 0 is the current chart.
    bool m_run;
    // CTrade *m_trade; // REMOVED: MQL4 uses procedural OrderSend/OrderClose

    // Constructor: uses MQL4's default 'int' type for color
    CPriceGuard(string inp_symbol, double inp_price, double inp_lot, color inp_color, long inp_chart_id)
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
        // m_trade = new CTrade; // REMOVED
        m_run = false;
        
        // m_trade.SetExpertMagicNumber(m_magic); // Replaced by using m_magic in OrderSend
        DrawLine();
        PrintFormat("CPriceGuard %s created magic: %d", m_name, m_magic);
    }
    
    ~CPriceGuard(){ClosePosition(); DeletLine(); /* delete m_trade; */ }
    //---
    void onTick();
    void onTimer();
    double ProfitNow();
    int FlipDir();
    int PositionsCount();
    bool Stop();
    bool Start(double inp_price, double inp_lot);
    
    int PriceState();
    // Converted ENUM_POSITION_TYPE to int (for OP_BUY/OP_SELL)
    bool OpenPosition(int inp_position_type);
    bool ClosePosition();
    bool DrawLine();
    bool DeletLine();
    
};
//+------------------------------------------------------------------+
//| Class implementations (MQL4)                                     |
//+------------------------------------------------------------------+

// MQL4 Helper: Normalize price based on the current symbol's Digits
double CPriceGuard::NormalizePrice(double price) const
{
    // Use the global predefined variable _Digits for normalization
    return NormalizeDouble(price, _Digits);
}

// MQL4 Helper: Get the correct entry price for OrderSend (Ask for Buy, Bid for Sell)
double CPriceGuard::GetOrderPrice(int cmd) const
{
    if (cmd == OP_BUY)
    {
        // Use the global predefined variable Ask
        return NormalizePrice(Ask);
    }
    // Use the global predefined variable Bid
    return NormalizePrice(Bid);
}

//+------------------------------------------------------------------+
//| Trading Logic Conversion (MQL5 Position -> MQL4 Order functions) |
//+------------------------------------------------------------------+
int CPriceGuard::PositionsCount(void)
{
    int count = 0;
    // MQL4 iterates through open orders
    for (int i = OrdersTotal() - 1; i >= 0; i--) {
        if (OrderSelect(i, SELECT_BY_POS, MODE_TRADES)) {
            // Filter by Symbol and Magic Number
            if (OrderSymbol() == m_symbol && OrderMagicNumber() == m_magic) {
                int type = OrderType();
                // The original MQL5 logic uses net position sign: +1 for Buy, -1 for Sell
                if (type == OP_BUY) {
                    count += 1;
                } else if (type == OP_SELL) {
                    count -= 1;
                }
            }
        }
    }
    m_positions_count = count;
    return(m_positions_count);
}

// MQL4 trading functions use int for command (OP_BUY/OP_SELL)
bool CPriceGuard::OpenPosition(int inp_position_type)
{
    if (m_lot <= 0) {
        Print("Lot size must be greater than zero.");
        return false;
    }
    
    int cmd = inp_position_type;
    double price = GetOrderPrice(cmd); // Ask or Bid

    // Send the order using MQL4's procedural OrderSend
    int ticket = OrderSend(
        m_symbol,                   // Symbol
        cmd,                        // Type (OP_BUY or OP_SELL)
        m_lot,                      // Volume
        price,                      // Price
        3,                          // Slippage in points (e.g., 3 points)
        0,                          // Stop Loss (0 for none)
        0,                          // Take Profit (0 for none)
        m_name,                     // Comment
        m_magic,                    // Magic Number
        0,                          // Expiration (0 for none)
        m_color                     // Arrow Color
    );
    
    if (ticket > 0) {
        m_ticlet = ticket;
        PrintFormat("Order sent successfully. Ticket: %d", ticket);
        return true;
    } else {
        PrintFormat("OrderSend failed. Error: %d", GetLastError());
        return false;
    }
}

bool CPriceGuard::ClosePosition()
{
    bool all_closed = true;
    
    // Iterate through all open orders for closure
    for (int i = OrdersTotal() - 1; i >= 0; i--) {
        if (OrderSelect(i, SELECT_BY_POS, MODE_TRADES)) {
            // 3. Check Symbol and Magic Number
            if (OrderSymbol() == m_symbol && OrderMagicNumber() == m_magic) {
                
                int type = OrderType();
                double close_price;
                
                // Set the price based on order type (Bid for Buy, Ask for Sell)
                if (type == OP_BUY) {
                    close_price = NormalizePrice(Bid);
                } else if (type == OP_SELL) {
                    close_price = NormalizePrice(Ask);
                } else {
                    // Skip pending orders, though MODE_TRADES should filter them out
                    continue;
                }
                
                // MQL4 OrderClose
                if (!OrderClose(
                    OrderTicket(),      // Order ticket
                    OrderLots(),        // Lot size to close
                    close_price,        // Close price
                    3,                  // Slippage in points
                    m_color             // Arrow color
                )) {
                    PrintFormat("OrderClose failed on ticket %d. Error: %d", OrderTicket(), GetLastError());
                    all_closed = false; // Mark as not all closed if one fails
                }
            }
        }
    }
    return all_closed;
}

double CPriceGuard::ProfitNow()
{
    m_profit_now = 0.0;
    
    // Iterate from the latest to the oldest order
    for (int i = OrdersTotal() - 1; i >= 0; i--) {
        if (OrderSelect(i, SELECT_BY_POS, MODE_TRADES)) {
            // Filter by Symbol and Magic Number
            if (OrderSymbol() == m_symbol && OrderMagicNumber() == m_magic) {
                // MQL4 OrderProfit() includes swap and commission by default
                m_profit_now += OrderProfit();
            }
        }
    }
    return(m_profit_now);
}

//+------------------------------------------------------------------+
//| Price State & FlipDir Conversion                                 |
//+------------------------------------------------------------------+
int CPriceGuard::PriceState(void)
{
    m_price_state_now = 0;
    
    // MQL4: Use MarketInfo or predefined variables for Ask/Bid. 
    // Using SymbolInfoDouble is compatible with modern MQL4.
    double current_bid = SymbolInfoDouble(m_symbol, SYMBOL_BID);
    double current_ask = SymbolInfoDouble(m_symbol, SYMBOL_ASK);
    
    // Original logic:
    if (current_ask < m_price) m_price_state_now = -1; // Price is above Ask (Sell Zone)
    if (current_bid > m_price) m_price_state_now = 1; // Price is below Bid (Buy Zone)
    
    return(m_price_state_now);
}

int CPriceGuard::FlipDir(void)
{
    PriceState();
    int current_flip_dir = 0;
    
    // Flip Up: Current state is Buy Zone (1) and previous state was NOT Buy Zone
    if(m_price_state_now == 1 && m_price_state_pre != 1){
        current_flip_dir = 1;
        m_flip_count ++;
    } 
    // Flip Down: Current state is Sell Zone (-1) and previous state was NOT Sell Zone
    else if (m_price_state_now == -1 && m_price_state_pre != -1){
        current_flip_dir = -1;
        m_flip_count ++;
    }
    
    m_flip_dir = current_flip_dir;
    m_price_state_pre = m_price_state_now;
    return(m_flip_dir);
}

//+------------------------------------------------------------------+
//| Graphical Object Conversion (MQL4 Object functions)              |
//+------------------------------------------------------------------+
bool CPriceGuard::DrawLine()
{
    // MQL4 ObjectCreate uses chart_id 0 for the current chart.
    bool m_result = ObjectCreate(0, m_name, OBJ_HLINE, 0, 0, m_price);
    
    if (m_result)
    {
        // MQL4 ObjectSetInteger is used, similar to MQL5
        ObjectSetInteger(0, m_name, OBJPROP_COLOR, m_color);
        ObjectSetInteger(0, m_name, OBJPROP_STYLE, STYLE_SOLID);
        ObjectSetInteger(0, m_name, OBJPROP_WIDTH, 1);
        ObjectSetInteger(0, m_name, OBJPROP_BACK, false);
        ObjectSetInteger(0, m_name, OBJPROP_SELECTABLE, false);
        ObjectSetInteger(0, m_name, OBJPROP_ZORDER, 1);
        
        // MQL4 ChartRedraw uses chart_id 0 for the current chart.
        ChartRedraw(0);
    }
    
    return(m_result);
}

bool CPriceGuard::DeletLine() 
{
    // MQL4 ObjectDelete uses chart_id 0 for the current chart.
    ObjectDelete(0, m_name);
    
    // MQL4 ObjectFind returns -1 if the object is NOT found.
    return (ObjectFind(0, m_name) < 0);
}

//+------------------------------------------------------------------+
//| onTick/onTimer/Control Flow (MQL4)                               |
//+------------------------------------------------------------------+
void CPriceGuard::onTick(void)
{
    if(!m_run){return;}
    
    ProfitNow();
    FlipDir();
    PositionsCount();
    
    // --- Trading Logic ---
    // The original MQL5 logic (simplified and completed):
    
    // Close Shorts on Flip Up
    if(m_flip_dir > 0 && m_positions_count < 0) {
        if(!ClosePosition()){return;}
    }
    // Close Longs on Flip Down
    if(m_flip_dir < 0 && m_positions_count > 0) {
        if(!ClosePosition()){return;}
    }
    
    // Open Long on Flip Up with no position
    if(m_flip_dir > 0 && m_positions_count == 0) {
        // The original code was incomplete, assuming Open Buy:
        OpenPosition(OP_BUY); 
    }
    // Open Short on Flip Down with no position
    if(m_flip_dir < 0 && m_positions_count == 0) {
        // The original code was incomplete, assuming Open Sell:
        OpenPosition(OP_SELL);
    }
}

// Minimal implementation of other methods for completeness
void CPriceGuard::onTimer(){}
bool CPriceGuard::Stop() { m_run = false; return true; }
bool CPriceGuard::Start(double inp_price, double inp_lot) 
{ 
    m_price = inp_price;
    m_lot = inp_lot;
    m_run = true; 
    DrawLine();
    return true; 
}
//+------------------------------------------------------------------+