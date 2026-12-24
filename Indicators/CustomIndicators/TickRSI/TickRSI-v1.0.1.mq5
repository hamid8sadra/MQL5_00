
//+------------------------------------------------------------------+
//|                                                          TickRSI.mq5 |
//|                             Copyright 2025, Your Name/Company. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright   "Copyright 2025, Your Name/Company."
#property link        "https://www.mql5.com"
#property version     "1.00"
#property description "Tick-based Relative Strength Index"

//--- indicator settings
#property indicator_separate_window
#property indicator_minimum 0
#property indicator_maximum 100
#property indicator_level1 30
#property indicator_level2 50
#property indicator_level3 70
#property indicator_buffers 1 // Only one buffer for TickRSI itself
#property indicator_plots   1
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrDodgerBlue
#property indicator_style1  STYLE_SOLID
#property indicator_width1  1

//--- input parameters
input int InpPeriodRSI=14; // Period for the tick-based RSI calculation
int inpPeriodRSI=InpPeriodRSI;

//--- indicator buffers
double    ExtRSIBuffer[];

//--- Global variables to maintain state across OnCalculate calls
MqlTick   last_processed_tick; // Stores the previously processed tick data
bool      first_tick_processed = false; // Flag to ensure proper initialization

double    sum_pos_tick = 0.0; // Accumulated sum of positive price changes per tick
double    sum_neg_tick = 0.0; // Accumulated sum of negative price changes per tick

//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
void OnInit()
{
   //--- check for input
   if(inpPeriodRSI < 1)
   {
      inpPeriodRSI = 14;
      PrintFormat("Incorrect value for input variable inpPeriodRSI = %d. Indicator will use value %d for calculations.",
                  inpPeriodRSI, inpPeriodRSI);
   }

   //--- indicator buffers mapping
   SetIndexBuffer(0, ExtRSIBuffer, INDICATOR_DATA);
   
   // Set empty value for plotting gaps
   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   //--- Set indicator short name
   IndicatorSetString(INDICATOR_SHORTNAME, "TickRSI(" + string(inpPeriodRSI) + ")");

   //--- **IMPORTANT:** Initialize historical data for sum_pos_tick and sum_neg_tick
   MqlTick ticks_history[];
   
   // Request a sufficient number of ticks to prime the RSI calculation.
   // We need at least 'inpPeriodRSI' tick movements to get a stable initial value.
   // Requesting 2x the period or a minimum of 200 ticks as a safety margin.
   int ticks_to_request = MathMax(200, 2 * inpPeriodRSI);

   // CopyTicks gets the most recent ticks if 'count' is specified.
   int history_count = CopyTicks(Symbol(), ticks_history, COPY_TICKS_ALL, 0, ticks_to_request);

   if (history_count > 0)
   {
      // Ensure we have enough ticks for the period after filtering for identical time_msc
      if (history_count < inpPeriodRSI + 1) // Need at least period + 1 ticks for initial diffs
      {
          PrintFormat("TickRSI: Not enough historical ticks (%d) for period %d. Initialization may be inaccurate.", history_count, inpPeriodRSI);
          // Fallback to minimal initialization or partial calculation
          if (history_count > 1)
          {
              last_processed_tick = ticks_history[0];
              first_tick_processed = true; // Mark as partially initialized
          }
          else
          {
              // Very little history, indicator will start plotting after first live tick
              Print("TickRSI: Very few historical ticks, starting from live data.");
              return; // Exit OnInit, OnCalculate will handle first live tick
          }
      }

      // Process historical ticks to initialize sum_pos_tick and sum_neg_tick
      // Simulate the tick-by-tick calculation from oldest to newest in the history array
      MqlTick current_h_tick;
      double current_h_price;
      double last_h_price;
      double diff;
      
      // Initialize with the oldest tick from the copied history
      last_processed_tick = ticks_history[0];
      last_h_price = (last_processed_tick.bid + last_processed_tick.ask) / 2.0;

      // Temporary variables for initial sums to avoid modifying global until ready
      double temp_sum_pos = 0.0;
      double temp_sum_neg = 0.0;

      // Calculate initial sums over the first 'inpPeriodRSI' ticks
      // This part mimics the initial sum calculation of the standard RSI
      int effective_ticks_for_init = 0;
      for (int i = 1; i < history_count; i++)
      {
         current_h_tick = ticks_history[i];
         current_h_price = (current_h_tick.bid + current_h_tick.ask) / 2.0;

         // Only consider ticks where price or time has actually changed significantly
         // to get meaningful movements for RSI.
         if (current_h_tick.time_msc == last_processed_tick.time_msc &&
             current_h_tick.bid == last_processed_tick.bid &&
             current_h_tick.ask == last_processed_tick.ask)
         {
             last_processed_tick = current_h_tick; // Update to skip this identical tick
             continue; // Skip identical ticks
         }

         diff = current_h_price - last_h_price;

         if (diff > 0)
            temp_sum_pos += diff;
         else
            temp_sum_neg += MathAbs(diff); // Ensure negative diff becomes positive for sum_neg

         last_h_price = current_h_price; // Update last price for next iteration
         last_processed_tick = current_h_tick; // Update last processed tick for next iteration
         effective_ticks_for_init++;

         // After we have enough effective ticks, normalize
         if (effective_ticks_for_init >= inpPeriodRSI)
         {
             // For the very first calculation, it's a simple average
             // Then, subsequent ticks use the SMA-like smoothing
             if (sum_pos_tick == 0 && sum_neg_tick == 0) // First stabilization
             {
                 sum_pos_tick = temp_sum_pos / inpPeriodRSI;
                 sum_neg_tick = temp_sum_neg / inpPeriodRSI;
             }
             else // Use SMA smoothing for subsequent ticks within the initialization loop
             {
                 sum_pos_tick = (sum_pos_tick * (inpPeriodRSI - 1) + (diff > 0 ? diff : 0)) / inpPeriodRSI;
                 sum_neg_tick = (sum_neg_tick * (inpPeriodRSI - 1) + (diff < 0 ? MathAbs(diff) : 0)) / inpPeriodRSI;
             }
             temp_sum_pos = 0; // Reset for next effective period if needed
             temp_sum_neg = 0;
         }
      }
      first_tick_processed = true; // Mark that initialization is done
   }
   else
   {
      Print("TickRSI: Failed to get historical ticks for initialization. Error: ", GetLastError());
      // As a fallback, initialize to neutral values or rely on first live tick
      sum_pos_tick = 1.0; 
      sum_neg_tick = 1.0; // Makes RSI 50
      first_tick_processed = false; // Will need to handle the very first live tick carefully
   }
    
   return;
}

//+------------------------------------------------------------------+
//| Custom indicator iteration function                              |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,      // size of the price array
                const int prev_calculated,  // bars already calculated
                const datetime &time[],     // time array
                const double &open[],       // open prices array
                const double &high[],       // high prices array
                const double &low[],        // low prices array
                const double &close[],      // close prices array
                const long &tick_volume[],  // tick volume array
                const long &volume[],       // real volume array
                const int &spread[])        // spread array
{
   // For tick-based indicators, we generally ignore the price arrays (open, high, etc.)
   // and focus on the latest tick using SymbolInfoTick().
   
   // If no new bars, return immediately. This is a common optimization for bar-based indicators,
   // but for tick indicators, we always try to get the latest tick.
   // However, to prevent unnecessary calls when no new bar-data is available, it's reasonable.
   if (rates_total <= prev_calculated && rates_total > 0)
   {
       // If prev_calculated matches rates_total, it means no new bars.
       // However, new ticks can still arrive on the *current* bar.
       // We'll proceed to fetch the latest tick.
       // If rates_total is 0 (chart just loaded), we'll let it process.
   }


   MqlTick current_tick;
   if (!SymbolInfoTick(Symbol(), current_tick))
   {
      // Failed to get current tick, return previous calculated value
      Print("TickRSI: Failed to get current tick. Error: ", GetLastError());
      return rates_total; // Or prev_calculated for safety
   }

   // --- Handle the very first live tick or indicator restart without full history
   if (!first_tick_processed)
   {
      last_processed_tick = current_tick;
      first_tick_processed = true;
      // Set current buffer value to EMPTY_VALUE until enough data is accumulated
      if (rates_total > 0)
      {
         ExtRSIBuffer[rates_total - 1] = EMPTY_VALUE;
      }
      return rates_total; // Return, will calculate on next tick
   }

   // --- Check if it's a truly new tick (price or time_msc changed)
   // This is crucial to avoid redundant calculations if OnCalculate is triggered
   // by something other than a new unique tick.
   if (current_tick.time_msc == last_processed_tick.time_msc &&
       current_tick.bid == last_processed_tick.bid &&
       current_tick.ask == last_processed_tick.ask)
   {
      // No new tick data, return without recalculating
      return rates_total;
   }

   // --- Calculate price change using Bid price (or (Bid+Ask)/2 if preferred)
   // Using Bid for consistency with how many EAs might interpret price.
   double new_price = current_tick.bid;
   double last_price = last_processed_tick.bid; // Use bid from the last *processed* tick

   double diff = new_price - last_price;
   double current_raise = 0.0;
   double current_fall = 0.0;
   
   if (diff > 0)
   {
      current_raise = diff;
   }
   else
   {
      current_fall = MathAbs(diff); // Ensure positive value for fall
   }
   
   // --- Apply smoothed moving average (SMA-like) for positive and negative changes
   // This is the core RSI calculation based on previous values
   sum_pos_tick = (sum_pos_tick * (inpPeriodRSI - 1) + current_raise) / inpPeriodRSI;
   sum_neg_tick = (sum_neg_tick * (inpPeriodRSI - 1) + current_fall) / inpPeriodRSI;
   
   // --- Calculate TickRSI
   double tick_rsi;
   if (sum_neg_tick != 0.0)
   {
      tick_rsi = 100.0 - (100.0 / (1.0 + sum_pos_tick / sum_neg_tick));
   }
   else // sum_neg_tick is zero
   {
      if (sum_pos_tick != 0.0) // Only positive changes
         tick_rsi = 100.0;
      else // Both sums are zero (no movement for a while)
         tick_rsi = 50.0; // Neutral value
   }

   // --- Store value in indicator buffer
   // For tick-based indicators, we always update the latest available bar's index.
   // rates_total - 1 corresponds to the current (last) bar being formed.
   if (rates_total > 0) // Ensure rates_total is valid before accessing buffer
   {
       ExtRSIBuffer[rates_total - 1] = tick_rsi;
   }

   // --- Update last_processed_tick for the next iteration
   last_processed_tick = current_tick;

   //--- Return new prev_calculated.
   return(rates_total);
}
//+------------------------------------------------------------------+
