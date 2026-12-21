//+------------------------------------------------------------------+
//|                                              PID_m_colorTrader.mq5 |
//|                                  Copyright 2026, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"

#property strict

#include <Trade/Trade.mqh>
#include <CTimeFilter.mqh>
CTrade trade;

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+
input group "=== Indicator parameters ==="
//--- Indicator parameters
input int    InpP              = 10;
input int    InpI              = 0;
input int    InpD              = 0;
input double InpMaxIntegral    = 1.0;
input group "=== EA Settings ==="
//--- Trading parameters
input double InpLots           = 0.01;
input ulong  InpMagic          = 123456;
input int    InpDeviation      = 20;

//--- Price filter
input bool   InpUsePriceFilter = true;
//+------------------------------------------------------------------+
//| Time filter settings                                              |
//+------------------------------------------------------------------+
input group "=== Time Filter ==="
input int InpTradingStartHour        = 0;
input int InpTradingStartMinute      = 0;
input int InpTradingDurationMinutes  = 1440;

input int InpBlockedStartHour1       = 0;
input int InpBlockedStartMinute1     = 0;
input int InpBlockedDurationMinutes1 = 0;

input int InpBlockedStartHour2       = 0;
input int InpBlockedStartMinute2     = 0;
input int InpBlockedDurationMinutes2 = 0;
CTimeFilter g_timeFilter;

//+------------------------------------------------------------------+
//| Indicator                                                        |
//+------------------------------------------------------------------+

int IndicatorHandle = INVALID_HANDLE;

//+------------------------------------------------------------------+
//| Initialize                                                       |
//+------------------------------------------------------------------+
int OnInit()
{
   if(_Period != PERIOD_M1)
   {
      Print("EA requires M1 timeframe.");
      return INIT_FAILED;
   }

   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(InpDeviation);
   trade.SetTypeFillingBySymbol(_Symbol);

   // PID_m_color_SATURATION = 0
   IndicatorHandle = iCustom(
      _Symbol,
      PERIOD_M1,
      "PID_MovingAverage",
      InpP,
      InpI,
      InpD,
      InpMaxIntegral,
      0,       // PID_m_color_SATURATION
      50.0,    // Integral m_color threshold
      5,       // Noise period
      0.50,    // Error threshold
      50.0     // Error gray percentage
   );

   if(IndicatorHandle == INVALID_HANDLE)
   {
      Print("Failed to load PID indicator. Error: ", GetLastError());
      return INIT_FAILED;
   }

   g_timeFilter.Configure(
      InpTradingStartHour,
      InpTradingStartMinute,
      InpTradingDurationMinutes,
      InpBlockedStartHour1,
      InpBlockedStartMinute1,
      InpBlockedDurationMinutes1,
      InpBlockedStartHour2,
      InpBlockedStartMinute2,
      InpBlockedDurationMinutes2
   );
   

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Deinitialize                                                     |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(IndicatorHandle != INVALID_HANDLE)
      IndicatorRelease(IndicatorHandle);
}

//+------------------------------------------------------------------+
//| Close all positions belonging to this EA                         |
//+------------------------------------------------------------------+
bool CloseManagedPositions()
{
   bool success = true;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0)
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagic)
         continue;

      if(!trade.PositionClose(ticket))
      {
         Print("Position close failed: ",
               trade.ResultRetcodeDescription());

         success = false;
      }
   }

   return success;
}

//+------------------------------------------------------------------+
//| Check whether a position of specified type exists                |
//+------------------------------------------------------------------+
bool HasPosition(const ENUM_POSITION_TYPE type)
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0)
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagic)
         continue;

      if((ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE) == type)
         return true;
   }

   return false;
}

//+------------------------------------------------------------------+
//| Get desired trading direction                                    |
//|  1 = Buy, -1 = Sell, 0 = No position                              |
//+------------------------------------------------------------------+
int GetSignal()
{
   if(BarsCalculated(IndicatorHandle) < 2)
      return 0;

   double ma[1];
   double m_color[1];

   // Read current indicator values.
   // The indicator holds the last closed candle values at index 0.

   if(CopyBuffer(IndicatorHandle, 0, 0, 1, ma) != 1)
      return 0;

   if(CopyBuffer(IndicatorHandle, 1, 0, 1, m_color) != 1)
      return 0;

   if(ma[0] == EMPTY_VALUE || !MathIsValidNumber(ma[0]))
      return 0;

   MqlTick tick;

   if(!SymbolInfoTick(_Symbol, tick))
      return 0;

   int m_colorIndex = (int)MathRound(m_color[0]);

   //--- Blue: Buy
   if(m_colorIndex == 1)
   {
      if(InpUsePriceFilter && tick.bid <= ma[0])
         return 0;

      return 1;
   }

   //--- Orange: Sell
   if(m_colorIndex == 2)
   {
      if(InpUsePriceFilter && tick.ask >= ma[0])
         return 0;

      return -1;
   }

   //--- Gray: No position
   return 0;
}

//+------------------------------------------------------------------+
//| Main trading logic                                               |
//+------------------------------------------------------------------+
void OnTick()
{
   int signal = GetSignal();

   //--- Determine desired position type
   ENUM_POSITION_TYPE desiredType;

   if(signal == 1)
      desiredType = POSITION_TYPE_BUY;
   else if(signal == -1)
      desiredType = POSITION_TYPE_SELL;
   else
   {
      CloseManagedPositions();
      return;
   }

   //--- Already have the desired position
   if(HasPosition(desiredType))
      return;

   //--- Close previous position before opening another
   if(!CloseManagedPositions())
      return;

   //--- Open new position
   if(!g_timeFilter.IsAllowed())
   return;
   
   bool result = false;

   if(signal == 1)
      result = trade.Buy(InpLots, _Symbol, 0, 0, 0, "PID Blue");
   else
      result = trade.Sell(InpLots, _Symbol, 0, 0, 0, "PID Orange");

   if(!result)
   {
      Print("Order failed: ", trade.ResultRetcodeDescription());
   }
}
//+------------------------------------------------------------------+
