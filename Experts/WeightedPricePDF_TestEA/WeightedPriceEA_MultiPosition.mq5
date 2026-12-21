
 //+------------------------------------------------------------------+
 //| WeightedPriceEA_MultiPosition.mq5                                |
 //| Multi-position EA for WeightedPricePDF conditions                |
 //+------------------------------------------------------------------+
 #property strict

 #include <Trade/Trade.mqh>

 CTrade trade;

 //==================================================================
 // Inputs
 //==================================================================

 enum PositionType
 {
    BUY,
    SELL
 };

 input PositionType position_type = BUY;
 input double       lot_size      = 0.01;
 input int          inp_max_positions = 1;

 input int          inp_period    = 60;
 input int          period_step   = 0;

 input int          upper_quantile = 95;
 input int          lower_quantile = 5;

 input bool         use_1M_candles = true;

 input bool         show_q50 = true;
 input bool         show_q95 = true;
 input bool         show_q05 = true;
 input bool         show_mode = true;

 input int          histogram_bins = 100;

 //--- Open conditions
 input int O01 = 0;   // Open Mode  vs Q50
 input int O02 = 0;   // Open Mode  vs Q95
 input int O03 = 0;   // Open Mode  vs Q05
 input int O04 = 0;   // Open Price vs Mode
 input int O05 = 0;   // Open Price vs Q05
 input int O06 = 0;   // Open Price vs Q50
 input int O07 = 0;   // Open Price vs Q95

 //--- Close conditions
 input int C01 = 0;   // Close Mode  vs Q50
 input int C02 = 0;   // Close Mode  vs Q95
 input int C03 = 0;   // Close Mode  vs Q05
 input int C04 = 0;   // Close Price vs Mode
 input int C05 = 0;   // Close Price vs Q05
 input int C06 = 0;   // Close Price vs Q50
 input int C07 = 0;   // Close Price vs Q95

 input bool debug_mode = false;

 //--- Trade settings
 input ulong magic_number = 2601001;

 //==================================================================
 // Globals
 //==================================================================

 string INDICATOR_NAME = "AdaptiveTrader\\WeightedPricePDF";

 int      g_indicator_handle = INVALID_HANDLE;
 datetime g_last_bar_time    = 0;

 int      g_actual_period    = 0;

 int      g_open_count       = 0;
 int      g_close_count      = 0;

 double   g_last_q50         = 0.0;
 double   g_last_q95         = 0.0;
 double   g_last_q05         = 0.0;
 double   g_last_mode        = 0.0;

 //--- Previous bar's evaluated OPEN condition
 bool     g_previous_open_condition = false;


 //+------------------------------------------------------------------+
 //| Debug                                                            |
 //+------------------------------------------------------------------+
 void DebugPrint(string text)
 {
    if(debug_mode)
       Print("[WeightedPriceEA_MultiPosition] ", text);
 }


 //+------------------------------------------------------------------+
 //| Calculate actual indicator period                                |
 //+------------------------------------------------------------------+
 int CalculateActualPeriod()
 {
    double value = (double)inp_period * MathPow(1.6, period_step);

    int period = (int)value;

    if(period < 1)
       period = 1;

    return period;
 }


 //+------------------------------------------------------------------+
 //| Create indicator handle                                          |
 //+------------------------------------------------------------------+
 bool CreateIndicator()
 {
    g_actual_period = CalculateActualPeriod();

    g_indicator_handle = iCustom(
       _Symbol,
       _Period,
       INDICATOR_NAME,

       //--- Indicator inputs
       g_actual_period,
       upper_quantile,
       lower_quantile,
       use_1M_candles,

       show_q50,
       show_q95,
       show_q05,
       show_mode,

       histogram_bins,
       debug_mode
    );

    if(g_indicator_handle == INVALID_HANDLE)
    {
       Print(
          "[WeightedPriceEA_MultiPosition] ERROR: Cannot create indicator. ",
          "Name=", INDICATOR_NAME,
          " Error=", GetLastError()
       );

       return false;
    }

    DebugPrint(
       StringFormat(
          "Indicator created. period=%d period_step=%d",
          g_actual_period,
          period_step
       )
    );

    return true;
 }


 //+------------------------------------------------------------------+
 //| Read indicator values                                            |
 //| shift=1 -> last CLOSED candle                                    |
 //+------------------------------------------------------------------+
 bool GetIndicatorValues(
    double &q50,
    double &q95,
    double &q05,
    double &mode
 )
 {
    if(g_indicator_handle == INVALID_HANDLE)
       return false;

    double buffer_q50[1];
    double buffer_q95[1];
    double buffer_q05[1];
    double buffer_mode[1];

    ResetLastError();

    if(CopyBuffer(g_indicator_handle, 0, 1, 1, buffer_q50) != 1)
       return false;

    if(CopyBuffer(g_indicator_handle, 1, 1, 1, buffer_q95) != 1)
       return false;

    if(CopyBuffer(g_indicator_handle, 2, 1, 1, buffer_q05) != 1)
       return false;

    if(CopyBuffer(g_indicator_handle, 3, 1, 1, buffer_mode) != 1)
       return false;

    q50  = buffer_q50[0];
    q95  = buffer_q95[0];
    q05  = buffer_q05[0];
    mode = buffer_mode[0];

    if(
       q50  == EMPTY_VALUE ||
       q95  == EMPTY_VALUE ||
       q05  == EMPTY_VALUE ||
       mode == EMPTY_VALUE
    )
    {
       return false;
    }

    return true;
 }


 //+------------------------------------------------------------------+
 //| Check one comparison                                             |
 //| relation: 1 = >, -1 = <, 0 = ignore                              |
 //+------------------------------------------------------------------+
 bool CompareValues(
    double left,
    double right,
    int relation
 )
 {
    if(relation == 0)
       return true;

    if(relation > 0)
       return (left > right);

    if(relation < 0)
       return (left < right);

    return false;
 }


 //+------------------------------------------------------------------+
 //| Compare current price with a level                               |
 //| relation: 1 = Bid > level, -1 = Ask < level, 0 = ignore          |
 //+------------------------------------------------------------------+
 bool ComparePrice(
    double level,
    int relation
 )
 {
    if(relation == 0)
       return true;

    double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

    if(relation > 0)
       return (bid > level);

    if(relation < 0)
       return (ask < level);

    return false;
 }


 //+------------------------------------------------------------------+
 //| Evaluate OPEN conditions                                         |
 //+------------------------------------------------------------------+
 bool EvaluateOpenConditions(
    double q50,
    double q95,
    double q05,
    double mode
 )
 {
    bool result = true;

    result = result && CompareValues(mode, q50, O01);
    result = result && CompareValues(mode, q95, O02);
    result = result && CompareValues(mode, q05, O03);

    result = result && ComparePrice(mode, O04);
    result = result && ComparePrice(q05, O05);
    result = result && ComparePrice(q50, O06);
    result = result && ComparePrice(q95, O07);

    return result;
 }


 //+------------------------------------------------------------------+
 //| Evaluate CLOSE conditions                                        |
 //+------------------------------------------------------------------+
 bool EvaluateCloseConditions(
    double q50,
    double q95,
    double q05,
    double mode
 )
 {
    bool result = true;

    result = result && CompareValues(mode, q50, C01);
    result = result && CompareValues(mode, q95, C02);
    result = result && CompareValues(mode, q05, C03);

    result = result && ComparePrice(mode, C04);
    result = result && ComparePrice(q05, C05);
    result = result && ComparePrice(q50, C06);
    result = result && ComparePrice(q95, C07);

    return result;
 }


 //+------------------------------------------------------------------+
 //| Check if at least one OPEN condition is active                   |
 //+------------------------------------------------------------------+
 bool HasOpenCondition()
 {
    return (
       O01 != 0 ||
       O02 != 0 ||
       O03 != 0 ||
       O04 != 0 ||
       O05 != 0 ||
       O06 != 0 ||
       O07 != 0
    );
 }


 //+------------------------------------------------------------------+
 //| Check if at least one CLOSE condition is active                  |
 //+------------------------------------------------------------------+
 bool HasCloseCondition()
 {
    return (
       C01 != 0 ||
       C02 != 0 ||
       C03 != 0 ||
       C04 != 0 ||
       C05 != 0 ||
       C06 != 0 ||
       C07 != 0
    );
 }


 //+------------------------------------------------------------------+
 //| Count positions belonging to this EA on this symbol              |
 //+------------------------------------------------------------------+
 int CountManagedPositions()
 {
    int count = 0;

    for(int i = PositionsTotal() - 1; i >= 0; i--)
    {
       ulong ticket = PositionGetTicket(i);

       if(ticket == 0)
          continue;

       if(PositionGetString(POSITION_SYMBOL) != _Symbol)
          continue;

       ulong magic = (ulong)PositionGetInteger(POSITION_MAGIC);

       if(magic != magic_number)
          continue;

       count++;
    }

    return count;
 }


 //+------------------------------------------------------------------+
 //| Check whether this EA has any open positions                     |
 //+------------------------------------------------------------------+
 bool HasOpenPosition()
 {
    return (CountManagedPositions() > 0);
 }


 //+------------------------------------------------------------------+
 //| Open BUY                                                         |
 //+------------------------------------------------------------------+
 bool OpenBuy()
 {
    trade.SetExpertMagicNumber(magic_number);

    bool result = trade.Buy(
       lot_size,
       _Symbol,
       0.0,
       0.0,
       0.0,
       "WeightedPriceEA_MultiPosition"
    );

    if(result)
    {
       g_open_count++;

       DebugPrint(
          StringFormat(
             "OPEN BUY | lot=%.2f | price=%.5f | positions=%d/%d",
             lot_size,
             SymbolInfoDouble(_Symbol, SYMBOL_ASK),
             CountManagedPositions(),
             inp_max_positions
          )
       );
    }
    else
    {
       DebugPrint(
          StringFormat(
             "OPEN BUY FAILED | retcode=%u | %s",
             trade.ResultRetcode(),
             trade.ResultRetcodeDescription()
          )
       );
    }

    return result;
 }


 //+------------------------------------------------------------------+
 //| Open SELL                                                        |
 //+------------------------------------------------------------------+
 bool OpenSell()
 {
    trade.SetExpertMagicNumber(magic_number);

    bool result = trade.Sell(
       lot_size,
       _Symbol,
       0.0,
       0.0,
       0.0,
       "WeightedPriceEA_MultiPosition"
    );

    if(result)
    {
       g_open_count++;

       DebugPrint(
          StringFormat(
             "OPEN SELL | lot=%.2f | price=%.5f | positions=%d/%d",
             lot_size,
             SymbolInfoDouble(_Symbol, SYMBOL_BID),
             CountManagedPositions(),
             inp_max_positions
          )
       );
    }
    else
    {
       DebugPrint(
          StringFormat(
             "OPEN SELL FAILED | retcode=%u | %s",
             trade.ResultRetcode(),
             trade.ResultRetcodeDescription()
          )
       );
    }

    return result;
 }


 //+------------------------------------------------------------------+
 //| Open position in selected direction                              |
 //+------------------------------------------------------------------+
 bool OpenPosition()
 {
    if(position_type == BUY)
       return OpenBuy();

    if(position_type == SELL)
       return OpenSell();

    return false;
 }


 //+------------------------------------------------------------------+
 //| Close all positions belonging to this EA on this symbol          |
 //+------------------------------------------------------------------+
 void CloseAllPositions()
 {
    trade.SetExpertMagicNumber(magic_number);

    // Iterate backwards because the position list changes on closing.
    for(int i = PositionsTotal() - 1; i >= 0; i--)
    {
       ulong ticket = PositionGetTicket(i);

       if(ticket == 0)
          continue;

       if(PositionGetString(POSITION_SYMBOL) != _Symbol)
          continue;

       ulong magic = (ulong)PositionGetInteger(POSITION_MAGIC);

       if(magic != magic_number)
          continue;

       if(trade.PositionClose(ticket))
       {
          g_close_count++;

          DebugPrint(
             StringFormat(
                "CLOSE SUCCESS | ticket=%I64u | price=%.5f",
                ticket,
                SymbolInfoDouble(_Symbol, SYMBOL_BID)
             )
          );
       }
       else
       {
          DebugPrint(
             StringFormat(
                "CLOSE FAILED | ticket=%I64u | retcode=%u | %s",
                ticket,
                trade.ResultRetcode(),
                trade.ResultRetcodeDescription()
             )
          );
       }
    }

    DebugPrint(
       StringFormat(
          "CLOSE ALL FINISHED | remaining_positions=%d",
          CountManagedPositions()
       )
    );
 }


 //+------------------------------------------------------------------+
 //| Process new bar                                                  |
 //+------------------------------------------------------------------+
 void ProcessNewBar()
 {
    double q50;
    double q95;
    double q05;
    double mode;

    if(!GetIndicatorValues(q50, q95, q05, mode))
    {
       DebugPrint("Indicator values unavailable.");
       return;
    }

    g_last_q50  = q50;
    g_last_q95  = q95;
    g_last_q05  = q05;
    g_last_mode = mode;

    //===============================================================
    // Evaluate OPEN condition on every valid new bar.
    // Update the previous state even when capacity is full.
    //===============================================================

    bool open_condition = false;

    if(HasOpenCondition())
    {
       open_condition = EvaluateOpenConditions(
          q50,
          q95,
          q05,
          mode
       );
    }

    // A new entry is allowed only on a false -> true transition.
    bool open_edge = (
       open_condition &&
       !g_previous_open_condition
    );

    g_previous_open_condition = open_condition;

    //===============================================================
    // CLOSE: close all managed positions when the CLOSE condition
    // is satisfied. Do not open again on this bar.
    //===============================================================

    int position_count = CountManagedPositions();

    if(position_count > 0 && HasCloseCondition())
    {
       bool close_signal = EvaluateCloseConditions(
          q50,
          q95,
          q05,
          mode
       );

       if(close_signal)
       {
          DebugPrint(
             StringFormat(
                "CLOSE SIGNAL | positions=%d | Q05=%.5f Q50=%.5f "
                "Q95=%.5f Mode=%.5f",
                position_count,
                q05,
                q50,
                q95,
                mode
             )
          );

          CloseAllPositions();
          return;
       }
    }

    //===============================================================
    // OPEN: only on a false -> true transition, and only if there
    // is available capacity.
    //===============================================================

    if(open_edge)
    {
       if(inp_max_positions > 0 &&
          CountManagedPositions() < inp_max_positions)
       {
          DebugPrint(
             StringFormat(
                "OPEN SIGNAL | Q05=%.5f Q50=%.5f Q95=%.5f Mode=%.5f",
                q05,
                q50,
                q95,
                mode
             )
          );

          OpenPosition();
       }
       else
       {
          DebugPrint(
             StringFormat(
                "OPEN EDGE DETECTED BUT CAPACITY FULL | positions=%d | max=%d",
                CountManagedPositions(),
                inp_max_positions
             )
          );
       }
    }

    //===============================================================
    // Compact debug line
    //===============================================================

    if(debug_mode)
    {
       double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
       double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

       Print(
          "[WeightedPriceEA_MultiPosition] BAR | ",
          "period=", g_actual_period,
          " | Bid=", DoubleToString(bid, _Digits),
          " | Ask=", DoubleToString(ask, _Digits),
          " | Q05=", DoubleToString(q05, _Digits),
          " | Q50=", DoubleToString(q50, _Digits),
          " | Q95=", DoubleToString(q95, _Digits),
          " | Mode=", DoubleToString(mode, _Digits),
          " | Positions=", CountManagedPositions(),
          "/", inp_max_positions,
          " | OpenCondition=", (open_condition ? "1" : "0"),
          " | OpenEdge=", (open_edge ? "1" : "0")
       );
    }
 }


 //+------------------------------------------------------------------+
 //| Expert initialization                                            |
 //+------------------------------------------------------------------+
 int OnInit()
 {
    trade.SetExpertMagicNumber(magic_number);

    if(inp_max_positions < 0)
    {
       Print(
          "[WeightedPriceEA_MultiPosition] ERROR: ",
          "inp_max_positions cannot be negative."
       );

       return INIT_PARAMETERS_INCORRECT;
    }

    if(!CreateIndicator())
       return INIT_FAILED;

    g_last_bar_time = iTime(_Symbol, _Period, 0);

    // Initial state is false. If the first evaluated condition is
    // true, the EA can open one position on that first evaluation.
    g_previous_open_condition = false;

    DebugPrint(
       StringFormat(
          "INIT | symbol=%s | timeframe=%s | period=%d | step=%d | max_positions=%d",
          _Symbol,
          EnumToString(_Period),
          g_actual_period,
          period_step,
          inp_max_positions
       )
    );

    return INIT_SUCCEEDED;
 }


 //+------------------------------------------------------------------+
 //| Expert deinitialization                                          |
 //+------------------------------------------------------------------+
 void OnDeinit(const int reason)
 {
    if(g_indicator_handle != INVALID_HANDLE)
    {
       IndicatorRelease(g_indicator_handle);
       g_indicator_handle = INVALID_HANDLE;
    }

    Print(
       "[WeightedPriceEA_MultiPosition] SUMMARY | ",
       "symbol=", _Symbol,
       " | timeframe=", EnumToString(_Period),
       " | period=", g_actual_period,
       " | step=", period_step,
       " | max_positions=", inp_max_positions,
       " | direction=", EnumToString(position_type),
       " | O=",
       O01,",",O02,",",O03,",",O04,",",O05,",",O06,",",O07,
       " | C=",
       C01,",",C02,",",C03,",",C04,",",C05,",",C06,",",C07,
       " | opened=", g_open_count,
       " | closed=", g_close_count
    );
 }


 //+------------------------------------------------------------------+
 //| Expert tick                                                      |
 //+------------------------------------------------------------------+
 void OnTick()
 {
    datetime current_bar_time = iTime(_Symbol, _Period, 0);

    if(current_bar_time == 0)
       return;

    // Process only once when a new chart candle appears.
    if(current_bar_time == g_last_bar_time)
       return;

    g_last_bar_time = current_bar_time;

    ProcessNewBar();
 }
 //+------------------------------------------------------------------+