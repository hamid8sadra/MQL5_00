//+------------------------------------------------------------------+
//|                                         ReadWeightedPricePDF.mq5 |
//|                                  Copyright 2026, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
input int m_shift = 100;
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
//---
   ReadWeightedPricePDF(m_shift);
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
   
  }
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| Read historical WeightedPricePDF values                          |
//+------------------------------------------------------------------+
void ReadWeightedPricePDF(const int shift)
{
   int handle = iCustom(
      _Symbol,
      PERIOD_M1,
      "AdaptiveTrader\\WeightedPricePDF",
      60,     // inp_period
      95,     // upper_quantile
      5,      // lower_quantile
      true,   // use_1M_candles
      false,  // show_q50
      false,  // show_q95
      false,  // show_q05
      false,  // show_mode
      100,    // histogram_bins
      false   // debug_mode
   );

   if(handle == INVALID_HANDLE)
   {
      Print("iCustom failed: ", GetLastError());
      return;
   }

   int calculated = BarsCalculated(handle);

   if(calculated <= shift)
   {
      Print("Indicator history is not ready. BarsCalculated=",
            calculated);

      IndicatorRelease(handle);
      return;
   }

   double q50[1];
   double q95[1];
   double q05[1];
   double mode[1];

   bool ok =
      CopyBuffer(handle, 0, shift, 1, q50) == 1 &&
      CopyBuffer(handle, 1, shift, 1, q95) == 1 &&
      CopyBuffer(handle, 2, shift, 1, q05) == 1 &&
      CopyBuffer(handle, 3, shift, 1, mode) == 1;

   if(!ok)
   {
      Print("CopyBuffer failed: ", GetLastError());
      IndicatorRelease(handle);
      return;
   }

   if(q50[0] == EMPTY_VALUE ||
      q95[0] == EMPTY_VALUE ||
      q05[0] == EMPTY_VALUE ||
      mode[0] == EMPTY_VALUE)
   {
      Print("Invalid historical indicator value at shift ", shift);
      IndicatorRelease(handle);
      return;
   }

   PrintFormat(
      "Shift=%d Q50=%.5f Q95=%.5f Q05=%.5f Mode=%.5f",
      shift,
      q50[0],
      q95[0],
      q05[0],
      mode[0]
   );

   IndicatorRelease(handle);
}