//+------------------------------------------------------------------+
//| CBoxMarket.mqh                                                   |
//| Symbol, price and volume helpers                                 |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_MARKET_MQH
#define CBOXTRADER_MARKET_MQH

#property strict

class CBoxMarket
{
public:

   static double Point(const string symbol)
   {
      return SymbolInfoDouble(symbol, SYMBOL_POINT);
   }

   static int Digits(const string symbol)
   {
      return (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
   }

   static double NormalizePrice(const string symbol, const double price)
   {
      return NormalizeDouble(price, Digits(symbol));
   }

   static double TickSize(const string symbol)
   {
      double tick  = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
      double point = Point(symbol);

      if(tick <= 0.0)
         tick = point;

      return tick;
   }

   //--- Broker minimum distance to the market, in price units.
   static double StopsDistance(const string symbol)
   {
      long stops_level =
         SymbolInfoInteger(symbol, SYMBOL_TRADE_STOPS_LEVEL);

      return (double)stops_level * Point(symbol);
   }

   static bool ReadTick(const string symbol, MqlTick &tick)
   {
      if(!SymbolInfoTick(symbol, tick))
         return false;

      return (tick.ask > 0.0 && tick.bid > 0.0);
   }

   static double Ask(const string symbol)
   {
      MqlTick tick;

      if(!SymbolInfoTick(symbol, tick))
         return 0.0;

      return NormalizePrice(symbol, tick.ask);
   }

   static double Bid(const string symbol)
   {
      MqlTick tick;

      if(!SymbolInfoTick(symbol, tick))
         return 0.0;

      return NormalizePrice(symbol, tick.bid);
   }

   //--- Returns 0.0 when the requested volume is not tradable as is.
   static double NormalizeLot(const string symbol, const double lot)
   {
      double min_lot = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
      double max_lot = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX);
      double step    = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);

      if(step <= 0.0 || lot < min_lot || lot > max_lot)
         return 0.0;

      double result = MathFloor(lot / step + 1e-8) * step;

      int digits = 0;
      double temp = step;

      while(digits < 8 &&
            MathAbs(temp - MathRound(temp)) > 1e-8)
      {
         temp *= 10.0;
         digits++;
      }

      result = NormalizeDouble(result, digits);

      if(result < min_lot || result > max_lot)
         return 0.0;

      return result;
   }
};

#endif // CBOXTRADER_MARKET_MQH
//+------------------------------------------------------------------+
