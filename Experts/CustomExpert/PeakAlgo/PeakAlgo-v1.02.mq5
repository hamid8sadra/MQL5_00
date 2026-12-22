//+------------------------------------------------------------------+
//|                                                     PeakAlgo.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#include <Trade/Trade.mqh>
CTrade trad;
enum enumStrtegy{st1,st2,st3};
input enumStrtegy strategy = st1;
input int shortPeriod = 10; //shortPeriod 5 1 30
input double tp_sl = 2; //tp_sl 1.5 .5 4
input double MAX_LOSS = 5; //MAX_LOSS 1 1 10
input double InpStep = 0.02; //InpStep .01 .01 .1  This is the acceleration factor of the Parabolic SAR indicator. A higher value makes the SAR react faster to price changes.
input double InpMaximum = 0.2; //InpMaximum .1 .05 .3 This is the upper limit of the acceleration factor for the Parabolic SAR.
input int StartHour = 9; 
input int DurationMinutes = 60; 
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
//---
   //trad.SetDeviationInPoints(100);
//---
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
//---
  }
//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
//---
   static datetime last_time = iTime(_Symbol,PERIOD_CURRENT,0);
   if(last_time == iTime(_Symbol,PERIOD_CURRENT,0) || iTime(_Symbol,PERIOD_CURRENT,0)==0) return;
   last_time = iTime(_Symbol,PERIOD_CURRENT,0);
//---
    if(!IsTimeWindowOpen(StartHour, DurationMinutes))return;
   Strategy1();
   TrailingStopBySAR(); // Call the trailing stop function on every new bar
}
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Returns SAR value and signal                                   |
//+------------------------------------------------------------------+
double GetSARValueAndSignal(int &signal)
{
    // Get SAR handle
    int sar_handle = iSAR(_Symbol, PERIOD_CURRENT, InpStep, InpMaximum);
    if (sar_handle < 0) {
        Print("Error getting SAR handle");
        return 0.0;
    }

    // Create a dynamic array for the SAR values
    double sar_values[];
    if (CopyBuffer(sar_handle, 0, 1, 1, sar_values) < 1) {
        Print("Error copying SAR buffer");
        return 0.0;
    }

    double sar_value = sar_values[0];
    double close_price = iClose(_Symbol, PERIOD_CURRENT, 1); // Close of previous bar

    if (sar_value < close_price) {
        // SAR is below the price, it's an uptrend (buy signal)
        signal = 1;
    } else if (sar_value > close_price) {
        // SAR is above the price, it's a downtrend (sell signal)
        signal = -1;
    } else {
        // SAR is at the price, no clear signal
        signal = 0;
    }
    return sar_value;
}
//+------------------------------------------------------------------+
//| Trailing stop function based on SAR values                       |
//+------------------------------------------------------------------+
void TrailingStopBySAR()
{
    int total_positions = PositionsTotal();
    if (total_positions == 0) return;
    int s;
    double sar_value = GetSARValueAndSignal(s); // 's' is a dummy variable, not used here, but required by the function signature
    if (sar_value == 0.0) return;

    for (int i = 0; i < total_positions; i++)
    {
        ulong ticket = PositionGetTicket(i);
        if (PositionSelectByTicket(ticket))
        {
            if (PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
            
            // Buy Position
            if (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY)
            {
                double current_sl = PositionGetDouble(POSITION_SL);
                // Check if the new SAR value is a valid, higher stop-loss
                if (sar_value > current_sl && sar_value < SymbolInfoDouble(_Symbol, SYMBOL_BID))
                {
                    trad.PositionModify(ticket, sar_value, PositionGetDouble(POSITION_TP));
                }
            }
            // Sell Position
            else if (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL)
            {
                double current_sl = PositionGetDouble(POSITION_SL);
                // Check if the new SAR value is a valid, lower stop-loss
                if (sar_value < current_sl && sar_value > SymbolInfoDouble(_Symbol, SYMBOL_ASK))
                {
                    trad.PositionModify(ticket, sar_value, PositionGetDouble(POSITION_TP));
                }
            }
        }
    }
}
//+------------------------------------------------------------------+
void Strategy1() {
    int bars = iBars(_Symbol, PERIOD_CURRENT);
    int hh_inx = iHighest(_Symbol, PERIOD_CURRENT, MODE_HIGH, shortPeriod-2, 2);
    int LL_inx = iLowest(_Symbol, PERIOD_CURRENT, MODE_LOW, shortPeriod-2, 2); // Corrected to MODE_LOW
    double hh = iHigh(_Symbol, PERIOD_CURRENT, hh_inx);
    double LL = iLow(_Symbol, PERIOD_CURRENT, LL_inx); // Corrected to iLow
    double c1 = iClose(_Symbol, PERIOD_CURRENT, 1);
    double sl_points = (hh - LL) / _Point; // Convert price difference to points
    double tp_points = tp_sl * sl_points;
    double lot_size = MAX_LOSS/sl_points;
    
    lot_size = ((double)((int)(lot_size/SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN))))*SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);

    int sar_signal = 0;
    double sar_value = GetSARValueAndSignal(sar_signal);

    // --- Buy Logic ---
    if (c1 > hh && sar_signal == 1) { // Added SAR confirmation
        trad.Buy(lot_size, _Symbol, SymbolInfoDouble(_Symbol, SYMBOL_ASK),
                 SymbolInfoDouble(_Symbol, SYMBOL_ASK) - (sl_points * _Point), // Corrected SL
                 SymbolInfoDouble(_Symbol, SYMBOL_ASK) + (tp_points * _Point)); // Corrected TP
    }

    // --- Sell Logic ---
    if (c1 < LL && sar_signal == -1) { // Added SAR confirmation
        trad.Sell(lot_size, _Symbol, SymbolInfoDouble(_Symbol, SYMBOL_BID),
                  SymbolInfoDouble(_Symbol, SYMBOL_BID) + (sl_points * _Point), // Corrected SL
                  SymbolInfoDouble(_Symbol, SYMBOL_BID) - (tp_points * _Point)); // Corrected TP
    }
}
//+------------------------------------------------------------------+
bool IsTimeWindowOpen(int start_hour, int duration_minutes)
{
    MqlDateTime current_time_struct;
    TimeCurrent(current_time_struct);
    
    int current_time_minutes = current_time_struct.hour * 60 + current_time_struct.min;
    int start_time_minutes = start_hour * 60;
    int end_time_minutes = (start_time_minutes + duration_minutes) % 1440; // Use modulo for rollover

    if (start_time_minutes <= end_time_minutes)
    {
        // Normal case (e.g., 09:00 to 11:00)
        return (current_time_minutes >= start_time_minutes && current_time_minutes < end_time_minutes);
    }
    else
    {
        // Rollover case (e.g., 23:00 to 02:00)
        return (current_time_minutes >= start_time_minutes || current_time_minutes < end_time_minutes);
    }
}