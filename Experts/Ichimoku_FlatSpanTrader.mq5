//+------------------------------------------------------------------+
//|                                      Ichimoku_FlatSpanTrader.mq5 |
//|                                  Copyright 2026, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version "1.00"
#property strict

#include <Trade/Trade.mqh>

CTrade trade;

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+

enum ENUM_TRADE_DIRECTION
{
   TRADE_BUY,
   TRADE_SELL,
   TRADE_BOTH
};

enum ENUM_ENTRY_MODE
{
   ENTRY_AT_SPAN_B,
   ENTRY_AT_MARKET
};


input group "General"
input ENUM_TRADE_DIRECTION trade_direction = TRADE_BOTH;
input double lot_size = 0.01;
input ulong magic_number = 26001;
input int deviation_points = 20;

input group "Ichimoku"
input int tenkan_period = 9;
input int kijun_period = 26;
input int senkou_b_period = 52;

input group "Execution"
input ENUM_ENTRY_MODE entry_mode = ENTRY_AT_SPAN_B;

input group "Strategy"
input int min_flat_spanB = 4;
input double span_tolerance_points = 0.0;
input double tp_to_sl = 4.0;
input int max_area_lookback = 500;

//+------------------------------------------------------------------+
//| Global variables                                                 |
//+------------------------------------------------------------------+

int ichimoku_handle = INVALID_HANDLE;

datetime last_bar_time = 0;

//+------------------------------------------------------------------+
//| Signal data                                                      |
//+------------------------------------------------------------------+

struct STradeSignal
{
   bool valid;

   ENUM_ORDER_TYPE order_type;

   double entry;
   double sl;
   double tp;

   int area_bars;
   int flat_bars;
};

//+------------------------------------------------------------------+
//| Initialization                                                   |
//+------------------------------------------------------------------+

int OnInit()
{
   if(!(tenkan_period < kijun_period &&
     kijun_period < senkou_b_period))
      {
         Print("Invalid Ichimoku parameter relationship.");
         return INIT_PARAMETERS_INCORRECT;
      }
   
   if(min_flat_spanB < 2 ||
      max_area_lookback < min_flat_spanB ||
      lot_size <= 0 ||
      tp_to_sl <= 0 ||
      span_tolerance_points < 0)
   {
      Print("Invalid input parameters.");
      return INIT_PARAMETERS_INCORRECT;
   }

   ichimoku_handle = iIchimoku(
      _Symbol,
      PERIOD_CURRENT,
      tenkan_period,
      kijun_period,
      senkou_b_period
   );

   if(ichimoku_handle == INVALID_HANDLE)
   {
      Print("Failed to create Ichimoku indicator.");
      return INIT_FAILED;
   }

   trade.SetExpertMagicNumber(magic_number);
   trade.SetDeviationInPoints(deviation_points);
   trade.SetTypeFillingBySymbol(_Symbol);

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Deinitialization                                                  |
//+------------------------------------------------------------------+

void OnDeinit(const int reason)
{
   if(ichimoku_handle != INVALID_HANDLE)
      IndicatorRelease(ichimoku_handle);
}

//+------------------------------------------------------------------+
//| Main                                                              |
//+------------------------------------------------------------------+


void OnTick()
{
   if(!IsNewBar())
      return;

   // Remove pending orders when their cloud area closes.
   CancelPendingOrdersIfAreaClosed();

   // Do not open multiple positions or pending orders.
   if(HasOwnTrade())
      return;

   if(trade_direction == TRADE_BUY ||
      trade_direction == TRADE_BOTH)
   {
      STradeSignal signal;

      if(GetBuySignal(signal))
      {
         ExecuteSignal(signal);
         return;
      }
   }

   if(trade_direction == TRADE_SELL ||
      trade_direction == TRADE_BOTH)
   {
      STradeSignal signal;

      if(GetSellSignal(signal))
      {
         ExecuteSignal(signal);
         return;
      }
   }
}


//+------------------------------------------------------------------+
//| New bar detection                                                 |
//+------------------------------------------------------------------+

bool IsNewBar()
{
   datetime current_time = iTime(_Symbol, PERIOD_CURRENT, 0);

   if(current_time == 0)
      return false;

   if(current_time != last_bar_time)
   {
      last_bar_time = current_time;
      return true;
   }

   return false;
}

//+------------------------------------------------------------------+
//| Get Ichimoku Span value                                           |
//| Buffers: 2 = Senkou Span A, 3 = Senkou Span B                    |
//| Shift includes the standard forward displacement.                |
//+------------------------------------------------------------------+

bool GetSpan(const int buffer,
             const int candle_shift,
             double &value)
{
   double data[1];

   int shifted_position = candle_shift - kijun_period;

   if(CopyBuffer(
      ichimoku_handle,
      buffer,
      shifted_position,
      1,
      data
   ) != 1)
   {
      return false;
   }

   value = data[0];

   if(value == EMPTY_VALUE)
      return false;

   return true;
}

//+------------------------------------------------------------------+
//| Direction condition                                               |
//+------------------------------------------------------------------+

bool IsBuyArea(const double span_a, const double span_b)
{
   return span_a < span_b;
}

bool IsSellArea(const double span_a, const double span_b)
{
   return span_a > span_b;
}

//+------------------------------------------------------------------+
//| Flat Span B condition                                             |
//+------------------------------------------------------------------+

bool IsFlatSpanB(const double current_value,
                 const double previous_value)
{
   double tolerance = span_tolerance_points * _Point;

   return MathAbs(current_value - previous_value) <= tolerance;
}

//+------------------------------------------------------------------+
//| Find the current contiguous cloud area                            |
//+------------------------------------------------------------------+

int GetAreaBars(const bool is_buy)
{
   int area_bars = 0;

   for(int shift = 1; shift <= max_area_lookback; shift++)
   {
      double span_a, span_b;

      if(!GetSpan(2, shift, span_a) ||
         !GetSpan(3, shift, span_b))
      {
         break;
      }

      bool valid_area = is_buy
                        ? IsBuyArea(span_a, span_b)
                        : IsSellArea(span_a, span_b);

      if(!valid_area)
         break;

      area_bars++;
   }

   return area_bars;
}

//+------------------------------------------------------------------+
//| Find a consecutive flat Span B section                           |
//| Searches from the most recent candle towards older candles.      |
//+------------------------------------------------------------------+

bool FindFlatSpanB(const int area_bars,
                   double &entry_price,
                   int &flat_start_shift)
{
   if(area_bars < min_flat_spanB)
      return false;

   double previous_value;

   if(!GetSpan(3, 1, previous_value))
      return false;

   int consecutive = 1;

   for(int shift = 2; shift <= area_bars; shift++)
   {
      double current_value;

      if(!GetSpan(3, shift, current_value))
         return false;

      if(IsFlatSpanB(current_value, previous_value))
      {
         consecutive++;
      }
      else
      {
         consecutive = 1;
      }

      if(consecutive >= min_flat_spanB)
      {
         // The entry is the Span B price at the beginning
         // of the detected flat section.
         flat_start_shift = shift - min_flat_spanB + 1;

         if(!GetSpan(3, flat_start_shift, entry_price))
            return false;

         return true;
      }

      previous_value = current_value;
   }

   return false;
}

//+------------------------------------------------------------------+
//| Validate Span B throughout the buy area                           |
//+------------------------------------------------------------------+

bool ValidateBuyArea(const int area_bars,
                     const double entry_price)
{
   double tolerance = span_tolerance_points * _Point;

   for(int shift = 1; shift <= area_bars; shift++)
   {
      double span_b;

      if(!GetSpan(3, shift, span_b))
         return false;

      if(span_b > entry_price + tolerance)
         return false;
   }

   return true;
}

//+------------------------------------------------------------------+
//| Validate Span B throughout the sell area                         |
//+------------------------------------------------------------------+

bool ValidateSellArea(const int area_bars,
                      const double entry_price)
{
   double tolerance = span_tolerance_points * _Point;

   for(int shift = 1; shift <= area_bars; shift++)
   {
      double span_b;

      if(!GetSpan(3, shift, span_b))
         return false;

      if(span_b < entry_price - tolerance)
         return false;
   }

   return true;
}

//+------------------------------------------------------------------+
//| Find minimum Span A in buy area                                   |
//+------------------------------------------------------------------+

bool GetBuyStopLoss(const int area_bars,
                    double &stop_loss)
{
   stop_loss = DBL_MAX;

   for(int shift = 1; shift <= area_bars; shift++)
   {
      double span_a;

      if(!GetSpan(2, shift, span_a))
         return false;

      if(span_a < stop_loss)
         stop_loss = span_a;
   }

   return stop_loss != DBL_MAX;
}

//+------------------------------------------------------------------+
//| Find maximum Span A in sell area                                 |
//+------------------------------------------------------------------+

bool GetSellStopLoss(const int area_bars,
                     double &stop_loss)
{
   stop_loss = -DBL_MAX;

   for(int shift = 1; shift <= area_bars; shift++)
   {
      double span_a;

      if(!GetSpan(2, shift, span_a))
         return false;

      if(span_a > stop_loss)
         stop_loss = span_a;
   }

   return stop_loss != -DBL_MAX;
}

//+------------------------------------------------------------------+
//| Build buy signal                                                  |
//+------------------------------------------------------------------+

bool GetBuySignal(STradeSignal &signal)
{
   signal.valid = false;

   // Rule 1: Span A < Span B
   int area_bars = GetAreaBars(true);

   if(area_bars < min_flat_spanB)
      return false;

   // Rule 2: Consecutive flat Span B
   double entry_price;
   int flat_shift;

   if(!FindFlatSpanB(area_bars, entry_price, flat_shift))
      return false;

   // Rule 3: Span B throughout buy area <= entry Span B
   if(!ValidateBuyArea(area_bars, entry_price))
      return false;

   // Rule 4: SL = minimum Span A in buy area
   double stop_loss;

   if(!GetBuyStopLoss(area_bars, stop_loss))
      return false;

   if(entry_price <= stop_loss)
      return false;

   double take_profit =
      entry_price + tp_to_sl * (entry_price - stop_loss);

   signal.valid = true;
   signal.entry = entry_price;
   signal.sl = stop_loss;
   signal.tp = take_profit;
   signal.area_bars = area_bars;
   signal.flat_bars = min_flat_spanB;

   return true;
}

//+------------------------------------------------------------------+
//| Build sell signal                                                 |
//+------------------------------------------------------------------+

bool GetSellSignal(STradeSignal &signal)
{
   signal.valid = false;

   // Rule 1: Span A > Span B
   int area_bars = GetAreaBars(false);

   if(area_bars < min_flat_spanB)
      return false;

   // Rule 2: Consecutive flat Span B
   double entry_price;
   int flat_shift;

   if(!FindFlatSpanB(area_bars, entry_price, flat_shift))
      return false;

   // Rule 3: Span B throughout sell area >= entry Span B
   if(!ValidateSellArea(area_bars, entry_price))
      return false;

   // Rule 4: SL = maximum Span A in sell area
   double stop_loss;

   if(!GetSellStopLoss(area_bars, stop_loss))
      return false;

   if(entry_price >= stop_loss)
      return false;

   double take_profit =
      entry_price - tp_to_sl * (stop_loss - entry_price);

   signal.valid = true;
   signal.entry = entry_price;
   signal.sl = stop_loss;
   signal.tp = take_profit;
   signal.area_bars = area_bars;
   signal.flat_bars = min_flat_spanB;

   return true;
}

//+------------------------------------------------------------------+
//| Check existing EA positions and pending orders                    |
//+------------------------------------------------------------------+

bool HasOwnTrade()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0)
         continue;

      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == (long)magic_number)
      {
         return true;
      }
   }

   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      ulong ticket = OrderGetTicket(i);

      if(ticket == 0)
         continue;

      if(OrderGetString(ORDER_SYMBOL) == _Symbol &&
         OrderGetInteger(ORDER_MAGIC) == (long)magic_number)
      {
         return true;
      }
   }

   return false;
}

//+------------------------------------------------------------------+
//| Execute signal                                                    |
//+------------------------------------------------------------------+

void ExecuteSignal(STradeSignal &signal)
{
   if(!signal.valid)
      return;

   MqlTick tick;

   if(!SymbolInfoTick(_Symbol, tick))
      return;

   bool is_buy = signal.sl < signal.entry;

   double entry;
   double sl;
   double tp;

   if(entry_mode == ENTRY_AT_MARKET)
   {
      // Use actual market entry price.
      entry = is_buy ? tick.ask : tick.bid;

      // Preserve the original SL distance.
      double sl_distance = MathAbs(signal.entry - signal.sl);

      // Recalculate SL and TP around market entry.
      sl = is_buy
           ? entry - sl_distance
           : entry + sl_distance;

      tp = is_buy
           ? entry + sl_distance * tp_to_sl
           : entry - sl_distance * tp_to_sl;
   }
   else
   {
      // Original Span B entry logic.
      entry = signal.entry;
      sl = signal.sl;
      tp = signal.tp;
   }

   entry = NormalizeDouble(entry, _Digits);
   sl = NormalizeDouble(sl, _Digits);
   tp = NormalizeDouble(tp, _Digits);

   bool result = false;

   if(is_buy)
   {
      if(entry_mode == ENTRY_AT_MARKET)
      {
         result = trade.Buy(
            lot_size, _Symbol, 0, sl, tp,
            "Ichimoku Flat Buy"
         );
      }
      else if(entry < tick.ask)
      {
         result = trade.BuyLimit(
            lot_size, entry, _Symbol, sl, tp,
            ORDER_TIME_GTC, 0, "Ichimoku Flat Buy"
         );
      }
      else if(entry > tick.ask)
      {
         result = trade.BuyStop(
            lot_size, entry, _Symbol, sl, tp,
            ORDER_TIME_GTC, 0, "Ichimoku Flat Buy"
         );
      }
      else
      {
         result = trade.Buy(
            lot_size, _Symbol, 0, sl, tp,
            "Ichimoku Flat Buy"
         );
      }
   }
   else
   {
      if(entry_mode == ENTRY_AT_MARKET)
      {
         result = trade.Sell(
            lot_size, _Symbol, 0, sl, tp,
            "Ichimoku Flat Sell"
         );
      }
      else if(entry > tick.bid)
      {
         result = trade.SellLimit(
            lot_size, entry, _Symbol, sl, tp,
            ORDER_TIME_GTC, 0, "Ichimoku Flat Sell"
         );
      }
      else if(entry < tick.bid)
      {
         result = trade.SellStop(
            lot_size, entry, _Symbol, sl, tp,
            ORDER_TIME_GTC, 0, "Ichimoku Flat Sell"
         );
      }
      else
      {
         result = trade.Sell(
            lot_size, _Symbol, 0, sl, tp,
            "Ichimoku Flat Sell"
         );
      }
   }

   if(result)
   {
      Print(
         "Order submitted. Mode: ", EnumToString(entry_mode),
         " Entry: ", entry,
         " SL: ", sl,
         " TP: ", tp
      );
   }
   else
   {
      Print(
         "Order failed. Retcode: ",
         trade.ResultRetcode(),
         " - ",
         trade.ResultRetcodeDescription()
      );
   }
   
   // DrawOrderLine
   if(result)
   {
      DrawOrderLine(
         is_buy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL
      );
   
      Print(
         "Order submitted. Mode: ", EnumToString(entry_mode),
         " Entry: ", entry,
         " SL: ", sl,
         " TP: ", tp
      );
   }
}

//+------------------------------------------------------------------+
//| CancelPendingOrdersIfAreaClosed                                  |
//+------------------------------------------------------------------+

void CancelPendingOrdersIfAreaClosed()
{
   double span_a, span_b;

   if(!GetSpan(2, 1, span_a) ||
      !GetSpan(3, 1, span_b))
      return;

   bool buy_area_closed = (span_a >= span_b);
   bool sell_area_closed = (span_a <= span_b);

   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      ulong ticket = OrderGetTicket(i);

      if(ticket == 0)
         continue;

      if(OrderGetString(ORDER_SYMBOL) != _Symbol ||
         OrderGetInteger(ORDER_MAGIC) != (long)magic_number)
         continue;

      ENUM_ORDER_TYPE type =
         (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);

      bool is_buy_pending =
         type == ORDER_TYPE_BUY_LIMIT ||
         type == ORDER_TYPE_BUY_STOP ||
         type == ORDER_TYPE_BUY_STOP_LIMIT;

      bool is_sell_pending =
         type == ORDER_TYPE_SELL_LIMIT ||
         type == ORDER_TYPE_SELL_STOP ||
         type == ORDER_TYPE_SELL_STOP_LIMIT;

      bool should_delete =
         (is_buy_pending && buy_area_closed) ||
         (is_sell_pending && sell_area_closed);

      if(should_delete)
      {
         if(trade.OrderDelete(ticket))
         {
            Print("Pending order deleted: ", ticket,
                  " - Ichimoku area closed.");
         }
         else
         {
            Print("Failed to delete pending order: ", ticket,
                  " - ", trade.ResultRetcodeDescription());
         }
      }
   }
}

//+------------------------------------------------------------------+
//| DrawOrderLine                                                    |
//+------------------------------------------------------------------+

void DrawOrderLine(const ENUM_ORDER_TYPE order_type)
{
   datetime time = TimeCurrent();

   string name = StringFormat(
      "Ichimoku_Order_%s_%I64d",
      order_type == ORDER_TYPE_BUY ? "BUY" : "SELL",
      (long)time
   );

   if(ObjectCreate(0, name, OBJ_VLINE, 0, time, 0))
   {
      ObjectSetInteger(0, name, OBJPROP_COLOR,
         order_type == ORDER_TYPE_BUY ? clrLimeGreen : clrTomato);
      ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_DOT);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
   }

   // Additional vertical line at the current time
   datetime current_time = TimeCurrent();
   string current_name = StringFormat("Ichimoku_Current_%I64d", (long)current_time);

   if(ObjectCreate(0, current_name, OBJ_VLINE, 0, current_time, 0))
   {
      ObjectSetInteger(0, current_name, OBJPROP_COLOR, clrWhite);
      ObjectSetInteger(0, current_name, OBJPROP_STYLE, STYLE_SOLID);
      ObjectSetInteger(0, current_name, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, current_name, OBJPROP_BACK, false);
   }

   ChartRedraw();
}