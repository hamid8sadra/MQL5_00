//+------------------------------------------------------------------+
//|                                              CBoxTrader.mqh      |
//|                        Box Trading Strategy with Visual Lines     |
//+------------------------------------------------------------------+
#property copyright "Your Name"
#property link      "https://www.mql5.com"
#property version   "5.0"

#ifndef CBOXTRADER_MQH
#define CBOXTRADER_MQH

#property strict

#include <Trade/Trade.mqh>

//+------------------------------------------------------------------+
//| Data structures                                                   |
//+------------------------------------------------------------------+

struct SBoxLevel
{
   double price;
   ulong  order_ticket;
   ulong  position_id;
   double profit;
   string position_type; // BUY, SELL

   // Incrementally maintained by CBoxTrader; avoids rescanning all history.
   double realized_profit;
   datetime execution_time;
};

enum EBoxStatus
{
   BOX_STATUS_NULL = 0,
   BOX_STATUS_OPENED,
   BOX_STATUS_CLOSED_BY_STOP_LOST_EXIT,
   BOX_STATUS_CLOSED_BY_TARGET_PROFIT_EXIT,
   BOX_STATUS_CLOSED_BY_BOUNDARY_EXIT
};

struct SBoxData
{
   datetime created_time;
   datetime open_time;
   datetime close_time;

   string   symbol;
   double   lot;
   string   filters_names;  // comma-separated, default ""
   string   filters_values; // comma-separated, default ""

   double   ask;
   double   bid;

   double   buy_start_price;
   double   sell_start_price;

   int      positions_distance_points;
   int      number_of_positions;
   int      first_start_points;

   double   positions_distance_slope; // default 1.0
   double   lot_slope;                // default 1.0

   SBoxLevel buy[];
   SBoxLevel sell[];

   bool     boundary_exit;
   double   boundary_upper_price;
   double   boundary_lower_price;

   double   box_profit;

   bool     stop_lost_exit;
   double   box_stop_lost;

   bool     target_profit_exit;
   double   box_target_profit;

   EBoxStatus box_status;
};

//+------------------------------------------------------------------+
//| CBoxTrader                                                        |
//+------------------------------------------------------------------+

class CBoxTrader
{
private:

   //--- Trading
   CTrade m_trade;

   int    m_magic_number;
   string m_comment;

   //--- Drawing settings
   int  m_box_levels_length;
   int  m_box_levels_width;
   int  m_box_border_width;
   int  m_box_font_size;
   bool m_draw_lines;

   //--- Box storage
   SBoxData m_boxes[];                 // Includes closed boxes when data retention is enabled.
   int      m_active_box_indices[];    // Only these boxes are processed on every tick.

   int  m_box_counter;
   bool m_create_box_data_array;

   //--- Incremental deal-history cursor
   datetime m_history_from_time;
   long     m_last_deal_time_msc;
   ulong    m_last_deal_ticket;
   bool     m_history_initialized;

   //--- General helpers

   double NormalizePrice(const string symbol,
                         const double price)
   {
      return NormalizeDouble(
         price,
         (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS)
      );
   }

   int GetDigits(const string symbol)
   {
      return (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
   }

   double GetPoint(const string symbol)
   {
      return SymbolInfoDouble(symbol, SYMBOL_POINT);
   }

   double GetAsk(const string symbol)
   {
      MqlTick tick;

      if(!SymbolInfoTick(symbol, tick))
         return 0.0;

      return NormalizePrice(symbol, tick.ask);
   }

   double GetBid(const string symbol)
   {
      MqlTick tick;

      if(!SymbolInfoTick(symbol, tick))
         return 0.0;

      return NormalizePrice(symbol, tick.bid);
   }

   //--- Normalize lot according to symbol specifications

   double NormalizeLot(const string symbol,
                       const double lot)
   {
      double min_lot = SymbolInfoDouble(
         symbol, SYMBOL_VOLUME_MIN
      );

      double max_lot = SymbolInfoDouble(
         symbol, SYMBOL_VOLUME_MAX
      );

      double step = SymbolInfoDouble(
         symbol, SYMBOL_VOLUME_STEP
      );

      if(step <= 0.0 || lot < min_lot || lot > max_lot)
         return 0.0;

      double normalized =
         MathFloor(lot / step + 1e-8) * step;

      int digits = 0;
      double temp = step;

      while(digits < 8 &&
            MathAbs(temp - MathRound(temp)) > 1e-8)
      {
         temp *= 10.0;
         digits++;
      }

      normalized = NormalizeDouble(normalized, digits);

      if(normalized < min_lot || normalized > max_lot)
         return 0.0;

      return normalized;
   }

   //--- Unique chart object prefix

   string BoxPrefix(const int index)
   {
      return StringFormat(
         "CBT_%d_%d_",
         m_magic_number,
         index
      );
   }

   //--- Check trade server result

   bool TradeRequestSucceeded()
   {
      uint retcode = m_trade.ResultRetcode();

      return (
         retcode == TRADE_RETCODE_DONE ||
         retcode == TRADE_RETCODE_PLACED ||
         retcode == TRADE_RETCODE_DONE_PARTIAL
      );
   }

   //+--------------------------------------------------------------+
   //| Drawing helpers                                                |
   //+--------------------------------------------------------------+

   datetime GetLineEndTime(const datetime start)
   {
      int seconds = PeriodSeconds(_Period);

      if(seconds <= 0)
         seconds = 60;

      return start + seconds * MathMax(1, m_box_levels_length);
   }

   void DrawHorizontalLevel(const int box_index,
                            const bool is_buy,
                            const int level_index)
   {
      if(!m_draw_lines)
         return;

      SBoxLevel level;

      if(is_buy)
         level = m_boxes[box_index].buy[level_index];
      else
         level = m_boxes[box_index].sell[level_index];

      string side = is_buy ? "B_" : "S_";

      string prefix = BoxPrefix(box_index);

      string line_name = prefix + side +
                         "LINE_" + IntegerToString(level_index);

      string text_name = prefix + side +
                         "TEXT_" + IntegerToString(level_index);

      datetime start = m_boxes[box_index].created_time;
      datetime end   = GetLineEndTime(start);

      if(ObjectFind(0, line_name) < 0)
      {
         ObjectCreate(
            0,
            line_name,
            OBJ_TREND,
            0,
            start,
            level.price,
            end,
            level.price
         );
      }

      // Always synchronize both anchors for this box.
      ObjectMove(0, line_name, 0, start, level.price);
      ObjectMove(0, line_name, 1, end, level.price);

      ObjectSetInteger(0, line_name, OBJPROP_COLOR, clrGray);
      ObjectSetInteger(0, line_name, OBJPROP_WIDTH,
                       m_box_levels_width);
      ObjectSetInteger(0, line_name, OBJPROP_STYLE, STYLE_DOT);
      ObjectSetInteger(0, line_name, OBJPROP_RAY_LEFT, false);
      ObjectSetInteger(0, line_name, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, line_name, OBJPROP_BACK, true);
      ObjectSetInteger(0, line_name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, line_name, OBJPROP_HIDDEN, true);

      if(ObjectFind(0, text_name) < 0)
      {
         ObjectCreate(
            0,
            text_name,
            OBJ_TEXT,
            0,
            start,
            level.price
         );
      }

      ObjectMove(0, text_name, 0, start, level.price);

      ObjectSetString(
         0,
         text_name,
         OBJPROP_TEXT,
         DoubleToString(level.profit, 2)
      );

      ObjectSetInteger(0, text_name, OBJPROP_COLOR, clrGray);
      ObjectSetInteger(0, text_name, OBJPROP_FONTSIZE,
                       m_box_font_size);
      ObjectSetInteger(0, text_name, OBJPROP_ANCHOR,
                       ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0, text_name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, text_name, OBJPROP_HIDDEN, true);
   }

   void DrawBoundaryLevel(const int index, const bool upper)
   {
      if(!m_draw_lines || !m_boxes[index].boundary_exit)
         return;

      string side = upper ? "BU_" : "BL_";
      string prefix = BoxPrefix(index);
      string line_name = prefix + side + "LINE";
      string text_name = prefix + side + "TEXT";
      double price = upper ? m_boxes[index].boundary_upper_price
                           : m_boxes[index].boundary_lower_price;
      datetime start = m_boxes[index].created_time;
      datetime end = GetLineEndTime(start);

      if(ObjectFind(0, line_name) < 0)
         ObjectCreate(0, line_name, OBJ_TREND, 0, start, price, end, price);
      ObjectMove(0, line_name, 0, start, price);
      ObjectMove(0, line_name, 1, end, price);
      ObjectSetInteger(0, line_name, OBJPROP_COLOR, clrGray);
      ObjectSetInteger(0, line_name, OBJPROP_WIDTH, m_box_levels_width);
      ObjectSetInteger(0, line_name, OBJPROP_STYLE, STYLE_DOT);
      ObjectSetInteger(0, line_name, OBJPROP_RAY_LEFT, false);
      ObjectSetInteger(0, line_name, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, line_name, OBJPROP_BACK, true);
      ObjectSetInteger(0, line_name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, line_name, OBJPROP_HIDDEN, true);

      if(ObjectFind(0, text_name) < 0)
         ObjectCreate(0, text_name, OBJ_TEXT, 0, start, price);
      ObjectMove(0, text_name, 0, start, price);
      ObjectSetString(0, text_name, OBJPROP_TEXT,
                      DoubleToString(m_boxes[index].box_profit, 2));
      ObjectSetInteger(0, text_name, OBJPROP_COLOR, clrGray);
      ObjectSetInteger(0, text_name, OBJPROP_FONTSIZE, m_box_font_size);
      ObjectSetInteger(0, text_name, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0, text_name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, text_name, OBJPROP_HIDDEN, true);
   }

   void UpdateBoundaryVisual(const int index, const bool upper)
   {
      if(!m_draw_lines || !m_boxes[index].boundary_exit)
         return;
      string side = upper ? "BU_" : "BL_";
      string prefix = BoxPrefix(index);
      string line_name = prefix + side + "LINE";
      string text_name = prefix + side + "TEXT";
      color c = clrGray;
      if(m_boxes[index].box_profit < 0.0) c = clrWhite;
      else if(m_boxes[index].box_profit > 0.0) c = clrYellow;
      if(ObjectFind(0, line_name) >= 0)
         ObjectSetInteger(0, line_name, OBJPROP_COLOR, c);
      if(ObjectFind(0, text_name) >= 0)
      {
         ObjectSetString(0, text_name, OBJPROP_TEXT,
                         DoubleToString(m_boxes[index].box_profit, 2));
         ObjectSetInteger(0, text_name, OBJPROP_COLOR, c);
      }
   }

   void DrawBox(const int index)
   {
      if(!m_draw_lines)
         return;

      string prefix = BoxPrefix(index);

      string vline = prefix + "VLINE";
      string label = prefix + "LABEL";

      datetime start = m_boxes[index].created_time;

      if(ObjectFind(0, vline) < 0)
         ObjectCreate(0, vline, OBJ_VLINE, 0, start, 0);

      ObjectMove(0, vline, 0, start, 0);

      ObjectSetInteger(0, vline, OBJPROP_COLOR, clrGray);
      ObjectSetInteger(0, vline, OBJPROP_WIDTH,
                       m_box_border_width);
      ObjectSetInteger(0, vline, OBJPROP_BACK, true);
      ObjectSetInteger(0, vline, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, vline, OBJPROP_HIDDEN, true);

      if(ObjectFind(0, label) < 0)
      {
         ObjectCreate(
            0,
            label,
            OBJ_TEXT,
            0,
            start,
            ChartGetDouble(0, CHART_PRICE_MAX)
         );
      }

      ObjectSetInteger(0, label, OBJPROP_COLOR, clrGray);
      ObjectSetInteger(0, label, OBJPROP_FONTSIZE,
                       m_box_font_size);
      ObjectSetInteger(0, label, OBJPROP_ANCHOR,
                       ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0, label, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, label, OBJPROP_HIDDEN, true);

      int nb = ArraySize(m_boxes[index].buy);
      int ns = ArraySize(m_boxes[index].sell);

      for(int i = 0; i < nb; i++)
         DrawHorizontalLevel(index, true, i);

      for(int i = 0; i < ns; i++)
         DrawHorizontalLevel(index, false, i);

      DrawBoundaryLevel(index, true);
      DrawBoundaryLevel(index, false);
      UpdateBoxLabel(index);
   }

   void UpdateBoxLabel(const int index)
   {
      if(!m_draw_lines)
         return;

      string prefix = BoxPrefix(index);

      string label = prefix + "LABEL";
      string vline = prefix + "VLINE";

      color c = clrGray;

      if(m_boxes[index].box_profit > 0.0)
         c = clrDodgerBlue;
      else if(m_boxes[index].box_profit < 0.0)
         c = clrRed;

      datetime label_time = m_boxes[index].created_time;

      double top_price = ChartGetDouble(
         0, CHART_PRICE_MAX
      );

      if(top_price <= 0.0)
         top_price = GetAsk(m_boxes[index].symbol);

      if(ObjectFind(0, label) >= 0)
      {
         ObjectMove(0, label, 0, label_time, top_price);

         ObjectSetString(
            0,
            label,
            OBJPROP_TEXT,
            DoubleToString(m_boxes[index].box_profit, 2)
            + "-" + IntegerToString(m_magic_number)
         );

         ObjectSetInteger(0, label, OBJPROP_COLOR, c);
      }

      if(ObjectFind(0, vline) >= 0)
         ObjectSetInteger(0, vline, OBJPROP_COLOR, c);
   }

   void UpdateLevelVisual(const int index,
                          const bool is_buy,
                          const int level_index)
   {
      if(!m_draw_lines)
         return;

      double profit;

      if(is_buy)
         profit = m_boxes[index].buy[level_index].profit;
      else
         profit = m_boxes[index].sell[level_index].profit;

      color c = clrGray;

      if(profit > 0.0)
         c = clrDodgerBlue;
      else if(profit < 0.0)
         c = clrRed;

      string side = is_buy ? "B_" : "S_";
      string prefix = BoxPrefix(index);

      string line_name = prefix + side +
                         "LINE_" + IntegerToString(level_index);

      string text_name = prefix + side +
                         "TEXT_" + IntegerToString(level_index);

      if(ObjectFind(0, line_name) >= 0)
         ObjectSetInteger(0, line_name, OBJPROP_COLOR, c);

      if(ObjectFind(0, text_name) >= 0)
      {
         ObjectSetString(
            0,
            text_name,
            OBJPROP_TEXT,
            DoubleToString(profit, 2)
         );

         ObjectSetInteger(0, text_name, OBJPROP_COLOR, c);
      }
   }

   void UpdateLines(const int index)
   {
      if(!m_draw_lines)
         return;

      if(m_boxes[index].close_time > 0)
         return;

      for(int i = 0; i < ArraySize(m_boxes[index].buy); i++)
         UpdateLevelVisual(index, true, i);

      for(int i = 0; i < ArraySize(m_boxes[index].sell); i++)
         UpdateLevelVisual(index, false, i);

      UpdateBoundaryVisual(index, true);
      UpdateBoundaryVisual(index, false);
      UpdateBoxLabel(index);
   }

   //+--------------------------------------------------------------+
   //| Trading and tracking helpers                                   |
   //+--------------------------------------------------------------+

   bool IsPendingOrderActive(const ulong ticket)
   {
      if(ticket == 0)
         return false;

      return OrderSelect(ticket);
   }

   bool IsPositionActive(const ulong position_id,
                         const string symbol)
   {
      if(position_id == 0)
         return false;

      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);

         if(ticket == 0)
            continue;

         if(PositionGetInteger(POSITION_IDENTIFIER) ==
            (long)position_id &&
            PositionGetString(POSITION_SYMBOL) == symbol)
         {
            return true;
         }
      }

      return false;
   }

   //--- Resolve a position identifier only during the rare market-entry fallback.
   //--- Normal tick processing no longer performs this historical scan.
   ulong FindPositionID(const ulong order_ticket,
                        datetime &execution_time)
   {
      if(order_ticket == 0)
         return 0;

      ulong result = 0;
      execution_time = 0;
      int total = HistoryDealsTotal();

      for(int i = 0; i < total; i++)
      {
         ulong deal = HistoryDealGetTicket(i);
         if(deal == 0 ||
            (ulong)HistoryDealGetInteger(deal, DEAL_ORDER) != order_ticket)
            continue;

         ENUM_DEAL_ENTRY entry = (ENUM_DEAL_ENTRY)
                                 HistoryDealGetInteger(deal, DEAL_ENTRY);
         if(entry != DEAL_ENTRY_IN && entry != DEAL_ENTRY_INOUT)
            continue;

         ulong id = (ulong)HistoryDealGetInteger(deal, DEAL_POSITION_ID);
         if(id == 0)
            continue;

         datetime deal_time = (datetime)HistoryDealGetInteger(deal, DEAL_TIME);
         if(result == 0 || deal_time < execution_time)
         {
            result = id;
            execution_time = deal_time;
         }
      }

      return result;
   }

   //--- Apply one newly discovered deal to a level.
   void ApplyHistoryDealToLevel(SBoxLevel &level,
                                const ulong order_ticket,
                                const ulong position_id,
                                const ENUM_DEAL_ENTRY entry,
                                const datetime deal_time,
                                const double deal_profit,
                                const double deal_swap,
                                const double deal_commission,
                                const double deal_fee)
   {
      if(position_id == 0)
         return;

      bool is_entry = (entry == DEAL_ENTRY_IN || entry == DEAL_ENTRY_INOUT);
      bool matches = (level.position_id == position_id);

      // A pending order's first entry deal establishes its position identifier.
      if(!matches && is_entry && level.order_ticket > 0 &&
         level.order_ticket == order_ticket)
      {
         if(level.position_id == 0)
            level.position_id = position_id;

         matches = (level.position_id == position_id);
      }

      if(!matches)
         return;

      level.realized_profit += deal_profit + deal_swap +
                               deal_commission + deal_fee;

      if(is_entry && deal_time > 0 &&
         (level.execution_time == 0 || deal_time < level.execution_time))
      {
         level.execution_time = deal_time;
      }
   }

   //--- Process only deals newer than the last processed deal.
   //--- The one-second overlap protects deals sharing the same server second;
   //--- the (time_msc, ticket) watermark prevents duplicate accounting.
   bool ProcessNewHistoryDeals()
   {
      datetime now = TimeCurrent();
      if(now <= 0 || ArraySize(m_active_box_indices) == 0)
         return false;

      datetime from_time = m_history_from_time;

      if(!m_history_initialized)
      {
         from_time = now;
         for(int a = 0; a < ArraySize(m_active_box_indices); a++)
         {
            int box_index = m_active_box_indices[a];
            if(box_index < 0 || box_index >= ArraySize(m_boxes))
               continue;

            datetime candidate = m_boxes[box_index].created_time - 1;
            if(candidate < from_time)
               from_time = candidate;
         }
      }

      if(from_time < 0)
         from_time = 0;
      if(from_time > now)
         from_time = now;

      if(!HistorySelect(from_time, now))
         return false;

      int total = HistoryDealsTotal();
      long newest_time_msc = m_last_deal_time_msc;
      ulong newest_ticket = m_last_deal_ticket;

      for(int i = 0; i < total; i++)
      {
         ulong deal = HistoryDealGetTicket(i);
         if(deal == 0)
            continue;

         long deal_time_msc = HistoryDealGetInteger(deal, DEAL_TIME_MSC);
         if(deal_time_msc < m_last_deal_time_msc ||
            (deal_time_msc == m_last_deal_time_msc &&
             deal <= m_last_deal_ticket))
            continue;

         if(deal_time_msc > newest_time_msc ||
            (deal_time_msc == newest_time_msc && deal > newest_ticket))
         {
            newest_time_msc = deal_time_msc;
            newest_ticket = deal;
         }

         ulong order_ticket = (ulong)HistoryDealGetInteger(deal, DEAL_ORDER);
         ulong position_id = (ulong)HistoryDealGetInteger(deal, DEAL_POSITION_ID);
         ENUM_DEAL_ENTRY entry = (ENUM_DEAL_ENTRY)
                                 HistoryDealGetInteger(deal, DEAL_ENTRY);
         datetime deal_time = (datetime)HistoryDealGetInteger(deal, DEAL_TIME);

         double deal_profit = HistoryDealGetDouble(deal, DEAL_PROFIT);
         double deal_swap = HistoryDealGetDouble(deal, DEAL_SWAP);
         double deal_commission = HistoryDealGetDouble(deal, DEAL_COMMISSION);
         double deal_fee = HistoryDealGetDouble(deal, DEAL_FEE);

         for(int a = 0; a < ArraySize(m_active_box_indices); a++)
         {
            int box_index = m_active_box_indices[a];
            if(box_index < 0 || box_index >= ArraySize(m_boxes))
               continue;

            for(int j = 0; j < ArraySize(m_boxes[box_index].buy); j++)
            {
               ApplyHistoryDealToLevel(m_boxes[box_index].buy[j],
                                       order_ticket, position_id, entry,
                                       deal_time, deal_profit, deal_swap,
                                       deal_commission, deal_fee);
            }

            for(int j = 0; j < ArraySize(m_boxes[box_index].sell); j++)
            {
               ApplyHistoryDealToLevel(m_boxes[box_index].sell[j],
                                       order_ticket, position_id, entry,
                                       deal_time, deal_profit, deal_swap,
                                       deal_commission, deal_fee);
            }
         }
      }

      m_last_deal_time_msc = newest_time_msc;
      m_last_deal_ticket = newest_ticket;
      m_history_from_time = (now > 0 ? now - 1 : 0);
      m_history_initialized = true;
      return true;
   }

   //--- Calculate floating profit for an open position

   double GetFloatingProfit(const ulong position_id,
                            const string symbol)
   {
      if(position_id == 0)
         return 0.0;

      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);

         if(ticket == 0)
            continue;

         if((ulong)PositionGetInteger(POSITION_IDENTIFIER)
            != position_id)
            continue;

         if(PositionGetString(POSITION_SYMBOL) != symbol)
            continue;

         return PositionGetDouble(POSITION_PROFIT)
                + PositionGetDouble(POSITION_SWAP);
      }

      return 0.0;
   }

   //--- Refresh one level. Realized profit is maintained by ProcessNewHistoryDeals().
   double RefreshLevel(SBoxLevel &level,
                       const string symbol,
                       datetime &first_execution)
   {
      if(level.execution_time > 0 &&
         (first_execution == 0 || level.execution_time < first_execution))
      {
         first_execution = level.execution_time;
      }

      double floating = GetFloatingProfit(level.position_id, symbol);
      level.profit = level.realized_profit + floating;
      return level.profit;
   }

   //--- Check whether a box has any active orders or positions

   bool HasActiveTrades(const int index)
   {
      for(int i = 0; i < ArraySize(m_boxes[index].buy); i++)
      {
         if(IsPendingOrderActive(
            m_boxes[index].buy[i].order_ticket))
            return true;

         if(IsPositionActive(
            m_boxes[index].buy[i].position_id,
            m_boxes[index].symbol))
            return true;
      }

      for(int i = 0; i < ArraySize(m_boxes[index].sell); i++)
      {
         if(IsPendingOrderActive(
            m_boxes[index].sell[i].order_ticket))
            return true;

         if(IsPositionActive(
            m_boxes[index].sell[i].position_id,
            m_boxes[index].symbol))
            return true;
      }

      return false;
   }

   //--- Delete partially planted orders after an error

   void RollbackOrders(const int index)
   {
      for(int i = 0; i < ArraySize(m_boxes[index].buy); i++)
      {
         ulong ticket = m_boxes[index].buy[i].order_ticket;

         if(ticket > 0 && OrderSelect(ticket))
            m_trade.OrderDelete(ticket);
      }

      for(int i = 0; i < ArraySize(m_boxes[index].sell); i++)
      {
         ulong ticket = m_boxes[index].sell[i].order_ticket;

         if(ticket > 0 && OrderSelect(ticket))
            m_trade.OrderDelete(ticket);
      }
   }

   //--- Place one pending order

   bool PlacePendingOrder(const bool is_buy,
                          const string symbol,
                          const double lot,
                          const double price,
                          const string comment,
                          ulong &ticket,
                          ulong &position_id)
   {
      ticket = 0;
      position_id = 0;
      m_trade.SetTypeFillingBySymbol(symbol);

      for(int attempt = 0; attempt < 4; attempt++)
      {
         MqlTick tick;
         if(!SymbolInfoTick(symbol, tick) || tick.ask <= 0.0 || tick.bid <= 0.0)
            continue;

         // If price has already crossed the requested stop level, enter at market.
         bool crossed = (is_buy ? tick.ask >= price : tick.bid <= price);
         if(crossed)
         {
            bool market_ok = is_buy
               ? m_trade.Buy(lot, symbol, 0.0, 0.0, 0.0, comment)
               : m_trade.Sell(lot, symbol, 0.0, 0.0, 0.0, comment);

            if(market_ok && TradeRequestSucceeded())
            {
               ulong deal = m_trade.ResultDeal();
               if(deal > 0 && HistoryDealSelect(deal))
                  position_id = (ulong)HistoryDealGetInteger(deal, DEAL_POSITION_ID);

               // Some servers expose the deal/position history a moment later.
               // Try the originating order and then the currently open position.
               if(position_id == 0)
               {
                  ulong market_order = m_trade.ResultOrder();
                  if(market_order > 0)
                  {
                     datetime execution_time = 0;
                     HistorySelect(TimeCurrent() - 86400, TimeCurrent() + 60);
                     position_id = FindPositionID(market_order, execution_time);
                  }
               }
               if(position_id == 0)
               {
                  for(int p = PositionsTotal() - 1; p >= 0; p--)
                  {
                     ulong position_ticket = PositionGetTicket(p);
                     if(position_ticket == 0)
                        continue;
                     if(PositionGetString(POSITION_SYMBOL) == symbol &&
                        PositionGetInteger(POSITION_MAGIC) == m_magic_number &&
                        PositionGetString(POSITION_COMMENT) == comment)
                     {
                        position_id = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
                        break;
                     }
                  }
               }
               if(position_id == 0)
               {
                  Print("CBoxTrader: Market entry accepted but position identifier is not available yet. Deal=", deal);
               }
               return true;
            }
         }
         else
         {
            bool pending_ok = is_buy
               ? m_trade.BuyStop(lot, price, symbol, 0.0, 0.0,
                                 ORDER_TIME_GTC, 0, comment)
               : m_trade.SellStop(lot, price, symbol, 0.0, 0.0,
                                  ORDER_TIME_GTC, 0, comment);

            if(pending_ok && TradeRequestSucceeded())
            {
               ticket = m_trade.ResultOrder();
               if(ticket > 0)
                  return true;
            }
         }

         // Recheck the live quote on the next attempt. If it crossed meanwhile,
         // the next iteration switches to a market entry instead of losing the level.
      }

      Print("CBoxTrader: Order placement failed after retries. Symbol=", symbol,
            " Price=", price, " Retcode=", m_trade.ResultRetcode(), " ",
            m_trade.ResultRetcodeDescription());
      return false;
   }

   //--- Remove one entry from the active-box index list.
   void RemoveActiveBoxAt(const int active_index)
   {
      int count = ArraySize(m_active_box_indices);
      if(active_index < 0 || active_index >= count)
         return;

      for(int i = active_index; i < count - 1; i++)
         m_active_box_indices[i] = m_active_box_indices[i + 1];

      ArrayResize(m_active_box_indices, count - 1);
   }

   //--- Return the newest active box without scanning retained history.
   int GetCurrentOpenBoxIndex()
   {
      int count = ArraySize(m_active_box_indices);
      if(count <= 0)
         return -1;

      int index = m_active_box_indices[count - 1];
      if(index < 0 || index >= ArraySize(m_boxes))
         return -1;

      return index;
   }

   //--- Deep-copy a box, including its dynamic level arrays.
   bool CopyBoxData(const SBoxData &source, SBoxData &destination)
   {
      destination.created_time = source.created_time;
      destination.open_time = source.open_time;
      destination.close_time = source.close_time;
      destination.symbol = source.symbol;
      destination.lot = source.lot;
      destination.filters_names = source.filters_names;
      destination.filters_values = source.filters_values;
      destination.ask = source.ask;
      destination.bid = source.bid;
      destination.buy_start_price = source.buy_start_price;
      destination.sell_start_price = source.sell_start_price;
      destination.positions_distance_points = source.positions_distance_points;
      destination.number_of_positions = source.number_of_positions;
      destination.first_start_points = source.first_start_points;
      destination.positions_distance_slope = source.positions_distance_slope;
      destination.lot_slope = source.lot_slope;
      destination.boundary_exit = source.boundary_exit;
      destination.boundary_upper_price = source.boundary_upper_price;
      destination.boundary_lower_price = source.boundary_lower_price;
      destination.box_profit = source.box_profit;
      destination.stop_lost_exit = source.stop_lost_exit;
      destination.box_stop_lost = source.box_stop_lost;
      destination.target_profit_exit = source.target_profit_exit;
      destination.box_target_profit = source.box_target_profit;
      destination.box_status = source.box_status;

      int nb = ArraySize(source.buy);
      int ns = ArraySize(source.sell);
      if(ArrayResize(destination.buy, nb) != nb ||
         ArrayResize(destination.sell, ns) != ns)
         return false;

      for(int i = 0; i < nb; i++)
         destination.buy[i] = source.buy[i];
      for(int i = 0; i < ns; i++)
         destination.sell[i] = source.sell[i];

      return true;
   }

   //--- Close only trades belonging to the specified box.
   void CloseBoxTrades(const int index)
   {
      m_trade.SetExpertMagicNumber(m_magic_number);
      m_trade.SetTypeFillingBySymbol(m_boxes[index].symbol);

      for(int i = 0; i < ArraySize(m_boxes[index].buy); i++)
      {
         ulong order_ticket = m_boxes[index].buy[i].order_ticket;
         if(order_ticket > 0 && OrderSelect(order_ticket))
         {
            if(!m_trade.OrderDelete(order_ticket) || !TradeRequestSucceeded())
               Print("CBoxTrader: Failed to delete box buy order ", order_ticket);
         }

         ulong position_id = m_boxes[index].buy[i].position_id;
         for(int p = PositionsTotal() - 1; p >= 0; p--)
         {
            ulong ticket = PositionGetTicket(p);
            if(ticket == 0)
               continue;
            if((ulong)PositionGetInteger(POSITION_IDENTIFIER) != position_id ||
               PositionGetString(POSITION_SYMBOL) != m_boxes[index].symbol)
               continue;
            if(!m_trade.PositionClose(ticket) || !TradeRequestSucceeded())
               Print("CBoxTrader: Failed to close box buy position ", ticket);
         }
      }

      for(int i = 0; i < ArraySize(m_boxes[index].sell); i++)
      {
         ulong order_ticket = m_boxes[index].sell[i].order_ticket;
         if(order_ticket > 0 && OrderSelect(order_ticket))
         {
            if(!m_trade.OrderDelete(order_ticket) || !TradeRequestSucceeded())
               Print("CBoxTrader: Failed to delete box sell order ", order_ticket);
         }

         ulong position_id = m_boxes[index].sell[i].position_id;
         for(int p = PositionsTotal() - 1; p >= 0; p--)
         {
            ulong ticket = PositionGetTicket(p);
            if(ticket == 0)
               continue;
            if((ulong)PositionGetInteger(POSITION_IDENTIFIER) != position_id ||
               PositionGetString(POSITION_SYMBOL) != m_boxes[index].symbol)
               continue;
            if(!m_trade.PositionClose(ticket) || !TradeRequestSucceeded())
               Print("CBoxTrader: Failed to close box sell position ", ticket);
         }
      }
   }

   //--- Apply a requested exit to one box.
   void CloseBox(const int index, const EBoxStatus reason)
   {
      if(index < 0 || index >= ArraySize(m_boxes) || m_boxes[index].close_time > 0)
         return;

      m_boxes[index].box_status = reason;
      CloseBoxTrades(index);
   }

   //--- Prepare and plant a complete box

   bool PlantBox(const string symbol,
                 const double lot,
                 const string filters_names,
                 const string filters_values,
                 const double buy_start,
                 const double sell_start,
                 const int distance_points,
                 const int number_of_positions,
                 const int first_start_points,
                 const double positions_distance_slope,
                 const double lot_slope,
                 const bool stop_lost_exit,
                 const double box_stop_lost,
                 const bool target_profit_exit,
                 const double box_target_profit,
                 const bool boundary_exit)
   {
      if(number_of_positions <= 0 || distance_points <= 0 || lot <= 0.0 ||
         !MathIsValidNumber(positions_distance_slope) ||
         !MathIsValidNumber(lot_slope) ||
         positions_distance_slope <= 0.0 || lot_slope <= 0.0)
      {
         Print("CBoxTrader: Invalid box parameters.");
         return false;
      }

      if(!SymbolSelect(symbol, true))
      {
         Print("CBoxTrader: Cannot select symbol ", symbol);
         return false;
      }

      MqlTick tick;
      if(!SymbolInfoTick(symbol, tick) || tick.ask <= 0.0 || tick.bid <= 0.0)
      {
         Print("CBoxTrader: Invalid market prices for ", symbol);
         return false;
      }

      double point = GetPoint(symbol);
      double tick_size = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
      if(point <= 0.0)
         return false;
      if(tick_size <= 0.0)
         tick_size = point;

      int digits = GetDigits(symbol);
      double b_start = NormalizePrice(symbol, buy_start);
      double s_start = NormalizePrice(symbol, sell_start);

      long stops_level = SymbolInfoInteger(symbol, SYMBOL_TRADE_STOPS_LEVEL);
      double min_distance = stops_level * point;

      if(b_start < tick.ask + min_distance - point * 0.1)
      {
         Print("CBoxTrader: Buy start price violates stop distance.");
         return false;
      }

      if(s_start > tick.bid - min_distance + point * 0.1)
      {
         Print("CBoxTrader: Sell start price violates stop distance.");
         return false;
      }

      int index = ArraySize(m_boxes);
      if(ArrayResize(m_boxes, index + 1) != index + 1)
         return false;

      m_boxes[index].created_time = TimeCurrent();
      m_boxes[index].open_time = 0;
      m_boxes[index].close_time = 0;
      m_boxes[index].symbol = symbol;
      m_boxes[index].lot = lot;
      m_boxes[index].filters_names = filters_names;
      m_boxes[index].filters_values = filters_values;
      m_boxes[index].ask = NormalizePrice(symbol, tick.ask);
      m_boxes[index].bid = NormalizePrice(symbol, tick.bid);
      m_boxes[index].buy_start_price = b_start;
      m_boxes[index].sell_start_price = s_start;
      m_boxes[index].positions_distance_points = distance_points;
      m_boxes[index].number_of_positions = number_of_positions;
      m_boxes[index].first_start_points = first_start_points;
      m_boxes[index].positions_distance_slope = positions_distance_slope;
      m_boxes[index].lot_slope = lot_slope;
      m_boxes[index].boundary_upper_price = 0.0;
      m_boxes[index].boundary_lower_price = 0.0;
      m_boxes[index].box_profit = 0.0;
      m_boxes[index].stop_lost_exit = stop_lost_exit;
      m_boxes[index].box_stop_lost = box_stop_lost;
      m_boxes[index].target_profit_exit = target_profit_exit;
      m_boxes[index].box_target_profit = box_target_profit;
      m_boxes[index].box_status = BOX_STATUS_OPENED;
      m_boxes[index].boundary_exit = boundary_exit;
      ArrayResize(m_boxes[index].buy, 0);
      ArrayResize(m_boxes[index].sell, 0);

      m_trade.SetExpertMagicNumber(m_magic_number);
      m_trade.SetDeviationInPoints(20);
      m_trade.SetTypeFillingBySymbol(symbol);

      // The order comment is class-level metadata. Filter values are stored in SBoxData.
      string order_comment = m_comment;
      bool success = true;
      double buy_price = b_start;
      double sell_price = s_start;

      for(int i = 0; i < number_of_positions; i++)
      {
         // The first level stays at the supplied start price.
         // Each following gap uses distance_points * slope^(level_index - 1).
         double raw_distance = 0.0;
         if(i > 0)
            raw_distance = (double)distance_points * MathPow(positions_distance_slope, i - 1);

         double raw_lot = lot * MathPow(lot_slope, i);
         double level_lot = 0.0;
         if(MathIsValidNumber(raw_lot) && raw_lot > 0.0)
            level_lot = NormalizeLot(symbol, raw_lot);

         bool valid_distance = (i == 0);
         double candidate_buy = buy_price;
         double candidate_sell = sell_price;

         if(i > 0 && MathIsValidNumber(raw_distance) &&
            raw_distance >= 1.0 &&
            raw_distance * point >= tick_size - point * 0.1 &&
            raw_distance <= 2147483647.0)
         {
            int level_distance = (int)raw_distance;
            candidate_buy = NormalizeDouble(buy_price + level_distance * point, digits);
            candidate_sell = NormalizeDouble(sell_price - level_distance * point, digits);
            valid_distance = (candidate_buy > buy_price && candidate_sell < sell_price);
         }

         // Advance the geometric price ladder even when this level's lot is invalid.
         // This prevents skipped lots from compressing the remaining price levels.
         if(valid_distance)
         {
            buy_price = candidate_buy;
            sell_price = candidate_sell;
         }
         else
         {
            continue;
         }

         // Invalid/too-small lots are skipped independently of the price ladder.
         if(level_lot <= 0.0)
            continue;

         // Buy side: append and place only if this level satisfies broker distance rules.
         if(candidate_buy >= tick.ask + min_distance - point * 0.1)
         {
            int n = ArraySize(m_boxes[index].buy);
            if(ArrayResize(m_boxes[index].buy, n + 1) != n + 1)
            {
               success = false;
               break;
            }

            m_boxes[index].buy[n].price = candidate_buy;
            m_boxes[index].buy[n].order_ticket = 0;
            m_boxes[index].buy[n].position_id = 0;
            m_boxes[index].buy[n].profit = 0.0;
            m_boxes[index].buy[n].position_type = "BUY";
            m_boxes[index].buy[n].realized_profit = 0.0;
            m_boxes[index].buy[n].execution_time = 0;

            if(!PlacePendingOrder(true, symbol, level_lot, candidate_buy,
                                  order_comment, m_boxes[index].buy[n].order_ticket,
                                  m_boxes[index].buy[n].position_id))
            {
               success = false;
               break;
            }
         }

         // Sell side: append and place only if this level satisfies broker distance rules.
         if(candidate_sell <= tick.bid - min_distance + point * 0.1)
         {
            int n = ArraySize(m_boxes[index].sell);
            if(ArrayResize(m_boxes[index].sell, n + 1) != n + 1)
            {
               success = false;
               break;
            }

            m_boxes[index].sell[n].price = candidate_sell;
            m_boxes[index].sell[n].order_ticket = 0;
            m_boxes[index].sell[n].position_id = 0;
            m_boxes[index].sell[n].profit = 0.0;
            m_boxes[index].sell[n].position_type = "SELL";
            m_boxes[index].sell[n].realized_profit = 0.0;
            m_boxes[index].sell[n].execution_time = 0;

            if(!PlacePendingOrder(false, symbol, level_lot, candidate_sell,
                                  order_comment, m_boxes[index].sell[n].order_ticket,
                                  m_boxes[index].sell[n].position_id))
            {
               success = false;
               break;
            }
         }
      }

      // Boundary levels continue the same geometric spacing sequence.
      if(boundary_exit && ArraySize(m_boxes[index].buy) > 0 &&
         ArraySize(m_boxes[index].sell) > 0)
      {
         int next_index = number_of_positions;
         double next_distance = (double)distance_points *
                                MathPow(positions_distance_slope,
                                        MathMax(0, next_index - 1));
         if(MathIsValidNumber(next_distance) && next_distance > 0.0)
         {
            double upper_base = m_boxes[index].buy[ArraySize(m_boxes[index].buy)-1].price;
            double lower_base = m_boxes[index].sell[ArraySize(m_boxes[index].sell)-1].price;
            m_boxes[index].boundary_upper_price = NormalizePrice(
               symbol, upper_base + next_distance * point);
            m_boxes[index].boundary_lower_price = NormalizePrice(
               symbol, lower_base - next_distance * point);
         }
         else
            m_boxes[index].boundary_exit = false;
      }

      if(!success)
      {
         RollbackOrders(index);
         ArrayResize(m_boxes, index);
         return false;
      }

      if(ArraySize(m_boxes[index].buy) == 0 && ArraySize(m_boxes[index].sell) == 0)
      {
         ArrayResize(m_boxes, index);
         Print("CBoxTrader: No valid levels could be placed.");
         return false;
      }

      int active_count = ArraySize(m_active_box_indices);
      if(ArrayResize(m_active_box_indices, active_count + 1) != active_count + 1)
      {
         RollbackOrders(index);
         ArrayResize(m_boxes, index);
         return false;
      }

      m_active_box_indices[active_count] = index;
      m_box_counter++;
      DrawBox(index);
      return true;
   }

   //+--------------------------------------------------------------+
   //| CSV helpers                                                     |
   //+--------------------------------------------------------------+

   string JoinPrices(const int index,
                     const bool is_buy)
   {
      string result = "";

      int digits = GetDigits(m_boxes[index].symbol);

      int count = is_buy
                  ? ArraySize(m_boxes[index].buy)
                  : ArraySize(m_boxes[index].sell);

      for(int i = 0; i < count; i++)
      {
         if(i > 0)
            result += ",";

         double price = is_buy
                        ? m_boxes[index].buy[i].price
                        : m_boxes[index].sell[i].price;

         result += DoubleToString(price, digits);
      }

      return result;
   }

   string JoinProfits(const int index,
                      const bool is_buy)
   {
      string result = "";

      int count = is_buy
                  ? ArraySize(m_boxes[index].buy)
                  : ArraySize(m_boxes[index].sell);

      for(int i = 0; i < count; i++)
      {
         if(i > 0)
            result += ",";

         double profit = is_buy
                         ? m_boxes[index].buy[i].profit
                         : m_boxes[index].sell[i].profit;

         result += DoubleToString(profit, 2);
      }

      return result;
   }

   string BoxStatusToString(const EBoxStatus status)
   {
      switch(status)
      {
         case BOX_STATUS_OPENED:
            return "opened";
         case BOX_STATUS_CLOSED_BY_STOP_LOST_EXIT:
            return "closed_by_stop_lost_exit";
         case BOX_STATUS_CLOSED_BY_TARGET_PROFIT_EXIT:
            return "closed_by_target_profit_exit";
         case BOX_STATUS_CLOSED_BY_BOUNDARY_EXIT:
            return "closed_by_boundary_exit";
         default:
            return "null";
      }
   }

   //--- Write CSV file for a specific symbol

   bool SaveSymbolToCsv(const string symbol)
   {
      string filename = StringFormat(
         "BoxData_%d_%s.csv",
         m_magic_number,
         symbol
      );

      int handle = FileOpen(
         filename,
         FILE_WRITE | FILE_CSV | FILE_ANSI,
         ','
      );

      if(handle == INVALID_HANDLE)
      {
         Print(
            "CBoxTrader: FileOpen failed. Error=",
            GetLastError()
         );

         return false;
      }

      int digits = GetDigits(symbol);

      FileWrite(
         handle,
         "created_time",
         "open_time",
         "close_time",
         "box_profit",
         "ask",
         "bid",
         "filters_names",
         "filters_values",
         "positions_distance_slope",
         "lot_slope",
         "buy_levels",
         "sell_levels",
         "buy_profits",
         "sell_profits",
         "buy_start_price",
         "sell_start_price",
         "positions_distance_points",
         "number_of_positions",
         "first_start_points"
      );

      for(int i = 0; i < ArraySize(m_boxes); i++)
      {
         if(m_boxes[i].symbol != symbol)
            continue;

         FileWrite(
            handle,

            TimeToString(m_boxes[i].created_time,
                         TIME_DATE | TIME_SECONDS),

            m_boxes[i].open_time == 0
            ? ""
            : TimeToString(m_boxes[i].open_time,
                           TIME_DATE | TIME_SECONDS),

            m_boxes[i].close_time == 0
            ? ""
            : TimeToString(m_boxes[i].close_time,
                           TIME_DATE | TIME_SECONDS),

            DoubleToString(m_boxes[i].box_profit, 2),

            DoubleToString(m_boxes[i].ask, digits),
            DoubleToString(m_boxes[i].bid, digits),

            m_boxes[i].filters_names,
            m_boxes[i].filters_values,
            DoubleToString(m_boxes[i].positions_distance_slope, 8),
            DoubleToString(m_boxes[i].lot_slope, 8),

            JoinPrices(i, true),
            JoinPrices(i, false),

            JoinProfits(i, true),
            JoinProfits(i, false),

            DoubleToString(m_boxes[i].buy_start_price, digits),
            DoubleToString(m_boxes[i].sell_start_price, digits),

            m_boxes[i].positions_distance_points,
            m_boxes[i].number_of_positions,
            m_boxes[i].first_start_points
         );
      }

      FileClose(handle);

      Print("CBoxTrader: Saved ", filename);

      return true;
   }

public:

   //+--------------------------------------------------------------+
   //| Constructor                                                    |
   //+--------------------------------------------------------------+

   CBoxTrader()
   {
      m_magic_number = 0;
      m_comment = "";

      m_box_levels_length = 200;
      m_box_levels_width = 1;
      m_box_border_width = 1;
      m_box_font_size = 8;

      m_draw_lines = true;

      m_box_counter = 0;
      m_create_box_data_array = false;

      m_history_from_time = 0;
      m_last_deal_time_msc = 0;
      m_last_deal_ticket = 0;
      m_history_initialized = false;

      ArrayResize(m_boxes, 0);
      ArrayResize(m_active_box_indices, 0);
   }

   //+--------------------------------------------------------------+
   //| Destructor                                                     |
   //+--------------------------------------------------------------+

   ~CBoxTrader()
   {
   }

   //+--------------------------------------------------------------+
   //| Initialization                                                 |
   //+--------------------------------------------------------------+

   void OnCreate(const int magic_number,
                 const string comment = "",
                 const int box_levels_length = 30,
                 const int box_levels_width = 1,
                 const int box_border_width = 1,
                 const int box_font_size = 8,
                 const bool draw_lines = true,
                 const bool create_box_data_array = false)
   {
      m_magic_number = magic_number;

      m_comment = (comment == "")
                  ? IntegerToString(magic_number)
                  : comment;

      m_box_levels_length = MathMax(1, box_levels_length);
      m_box_levels_width = MathMax(1, box_levels_width);
      m_box_border_width = MathMax(1, box_border_width);
      m_box_font_size = MathMax(1, box_font_size);

      m_draw_lines = draw_lines;
      m_create_box_data_array = create_box_data_array;

      m_trade.SetExpertMagicNumber(m_magic_number);
      m_trade.SetDeviationInPoints(20);
      m_trade.LogLevel(LOG_LEVEL_ERRORS);
   }

   //+--------------------------------------------------------------+
   //| OnTick                                                         |
   //+--------------------------------------------------------------+

   void OnTick()
   {
      // Closed boxes are retained for CSV/export but never revisited per tick.
      if(ArraySize(m_active_box_indices) == 0)
         return;

      // One incremental history pass per class tick, not one full-history scan
      // for every level in every box.
      if(!ProcessNewHistoryDeals())
         return;

      for(int a = 0; a < ArraySize(m_active_box_indices); a++)
      {
         int b = m_active_box_indices[a];
         if(b < 0 || b >= ArraySize(m_boxes))
         {
            RemoveActiveBoxAt(a);
            a--;
            continue;
         }

         datetime first_execution = 0;
         double total_profit = 0.0;

         //--- Refresh buy levels
         for(int i = 0; i < ArraySize(m_boxes[b].buy); i++)
         {
            total_profit += RefreshLevel(m_boxes[b].buy[i],
                                         m_boxes[b].symbol,
                                         first_execution);
         }

         //--- Refresh sell levels
         for(int i = 0; i < ArraySize(m_boxes[b].sell); i++)
         {
            total_profit += RefreshLevel(m_boxes[b].sell[i],
                                         m_boxes[b].symbol,
                                         first_execution);
         }

         //--- Record the earliest execution time for this box.
         if(first_execution > 0 && m_boxes[b].open_time == 0)
         {
            m_boxes[b].open_time = first_execution;

            if(m_draw_lines)
            {
               string vline = BoxPrefix(b) + "VLINE";
               if(ObjectFind(0, vline) >= 0)
                  ObjectMove(0, vline, 0, first_execution, 0);
            }
         }

         m_boxes[b].box_profit = total_profit;

         //--- Retry a previously requested exit if some trades remain.
         if(m_boxes[b].box_status == BOX_STATUS_CLOSED_BY_STOP_LOST_EXIT ||
            m_boxes[b].box_status == BOX_STATUS_CLOSED_BY_TARGET_PROFIT_EXIT ||
            m_boxes[b].box_status == BOX_STATUS_CLOSED_BY_BOUNDARY_EXIT)
         {
            CloseBoxTrades(b);
         }
         else
         {
            //--- Stop-loss exit.
            if(m_boxes[b].stop_lost_exit &&
               m_boxes[b].box_stop_lost > 0.0 &&
               m_boxes[b].box_profit < -m_boxes[b].box_stop_lost)
            {
               CloseBox(b, BOX_STATUS_CLOSED_BY_STOP_LOST_EXIT);
            }

            //--- Boundary exit.
            if(m_boxes[b].close_time == 0 &&
               m_boxes[b].box_status == BOX_STATUS_OPENED &&
               m_boxes[b].boundary_exit)
            {
               double current_bid = GetBid(m_boxes[b].symbol);
               double current_ask = GetAsk(m_boxes[b].symbol);
               bool upper_hit = (current_ask >= m_boxes[b].boundary_upper_price);
               bool lower_hit = (current_bid <= m_boxes[b].boundary_lower_price);

               if((m_boxes[b].boundary_upper_price > 0.0 && upper_hit) ||
                  (m_boxes[b].boundary_lower_price > 0.0 && lower_hit))
               {
                  CloseBox(b, BOX_STATUS_CLOSED_BY_BOUNDARY_EXIT);
               }
            }

            //--- Target-profit exit.
            if(m_boxes[b].close_time == 0 &&
               m_boxes[b].box_status == BOX_STATUS_OPENED &&
               m_boxes[b].target_profit_exit &&
               m_boxes[b].box_profit >= m_boxes[b].box_target_profit)
            {
               CloseBox(b, BOX_STATUS_CLOSED_BY_TARGET_PROFIT_EXIT);
            }
         }

         UpdateLines(b);

         //--- Close detection.
         if(!HasActiveTrades(b))
         {
            m_boxes[b].close_time = TimeCurrent();
            if(m_boxes[b].box_status == BOX_STATUS_OPENED)
               m_boxes[b].box_status = BOX_STATUS_NULL;

            UpdateLines(b);

            // Remove from the hot path. Retained historical records remain intact.
            RemoveActiveBoxAt(a);
            a--;

            if(!m_create_box_data_array)
            {
               int remaining = ArraySize(m_boxes);
               for(int k = b; k < remaining - 1; k++)
               {
                  if(!CopyBoxData(m_boxes[k + 1], m_boxes[k]))
                     Print("CBoxTrader: Failed to shift box data while removing a closed box.");
               }
               ArrayResize(m_boxes, remaining - 1);

               // The stored box indices after the removed item have shifted left.
               for(int k = 0; k < ArraySize(m_active_box_indices); k++)
               {
                  if(m_active_box_indices[k] > b)
                     m_active_box_indices[k]--;
               }
            }
         }
      }
   }

   //+--------------------------------------------------------------+
   //| Current box data and controls                                   |
   //+--------------------------------------------------------------+

   // Returns false when there is no currently open box.
   bool GetBoxData(SBoxData &data)
   {
      int index = GetCurrentOpenBoxIndex();
      if(index < 0)
         return false;

      return CopyBoxData(m_boxes[index], data);
   }

   // Returns all retained box records. This is available only when
   // create_box_data_array was enabled in OnCreate().
   bool GetBoxDataArray(SBoxData &data[])
   {
      if(!m_create_box_data_array)
         return false;

      int count = ArraySize(m_boxes);
      if(ArrayResize(data, count) != count)
         return false;

      for(int i = 0; i < count; i++)
      {
         if(!CopyBoxData(m_boxes[i], data[i]))
            return false;
      }
      return (count > 0);
   }

   bool ToggleStopLostExit()
   {
      int index = GetCurrentOpenBoxIndex();
      if(index < 0)
         return false;

      m_boxes[index].stop_lost_exit = !m_boxes[index].stop_lost_exit;
      return m_boxes[index].stop_lost_exit;
   }

   bool ToggleBoundaryExit()
   {
      int index = GetCurrentOpenBoxIndex();
      if(index < 0)
         return false;

      m_boxes[index].boundary_exit = !m_boxes[index].boundary_exit;
      return m_boxes[index].boundary_exit;
   }

   bool ToggleProfitExit()
   {
      int index = GetCurrentOpenBoxIndex();
      if(index < 0)
         return false;

      m_boxes[index].target_profit_exit = !m_boxes[index].target_profit_exit;
      return m_boxes[index].target_profit_exit;
   }

   // Buy levels are returned in ascending price order.
   bool GetBuyLevels(double &levels[])
   {
      int index = GetCurrentOpenBoxIndex();
      if(index < 0)
         return false;

      int count = ArraySize(m_boxes[index].buy);
      if(ArrayResize(levels, count) != count)
         return false;

      for(int i = 0; i < count; i++)
         levels[i] = m_boxes[index].buy[i].price;

      ArraySort(levels);
      return (count > 0);
   }

   // Sell levels are returned in descending price order.
   bool GetSellLevels(double &levels[])
   {
      int index = GetCurrentOpenBoxIndex();
      if(index < 0)
         return false;

      int count = ArraySize(m_boxes[index].sell);
      if(ArrayResize(levels, count) != count)
         return false;

      for(int i = 0; i < count; i++)
         levels[i] = m_boxes[index].sell[i].price;

      ArraySort(levels);
      for(int i = 0; i < count / 2; i++)
      {
         double temp = levels[i];
         levels[i] = levels[count - 1 - i];
         levels[count - 1 - i] = temp;
      }
      return (count > 0);
   }

   //+--------------------------------------------------------------+
   //| Plant positions: explicit prices                               |
   //+--------------------------------------------------------------+

   bool PlantPositions(
      const string symbol,
      const double lot,
      const string filters_names,
      const double buy_start_price,
      const double sell_start_price,
      const int positions_distance_points,
      const int number_of_positions,
      const string filters_values = "",
      const double positions_distance_slope = 1.0,
      const double lot_slope = 1.0,
      const bool stop_lost_exit = false,
      const double box_stop_lost = 0.0,
      const bool target_profit_exit = false,
      const double box_target_profit = 10.0,
      const bool boundary_exit = false)
   {
      return PlantBox(
         symbol, lot, filters_names, filters_values,
         buy_start_price, sell_start_price,
         positions_distance_points, number_of_positions, -1,
         positions_distance_slope, lot_slope,
         stop_lost_exit, box_stop_lost, target_profit_exit, box_target_profit,
         boundary_exit);
   }

   //+--------------------------------------------------------------+
   //| Plant positions: relative to market                            |
   //+--------------------------------------------------------------+

   bool PlantPositions(
      const string symbol,
      const double lot,
      const string filters_names,
      const int first_start_points,
      const int positions_distance_points,
      const int number_of_positions,
      const string filters_values = "",
      const double positions_distance_slope = 1.0,
      const double lot_slope = 1.0,
      const bool stop_lost_exit = false,
      const double box_stop_lost = 0.0,
      const bool target_profit_exit = false,
      const double box_target_profit = 10.0,
      const bool boundary_exit = false)
   {
      if(first_start_points <= 0)
      {
         Print("CBoxTrader: first_start_points must be positive.");
         return false;
      }

      double ask = GetAsk(symbol);
      double bid = GetBid(symbol);
      double point = GetPoint(symbol);
      if(ask <= 0.0 || bid <= 0.0 || point <= 0.0)
         return false;

      double buy_start = NormalizePrice(symbol, ask + first_start_points * point);
      double sell_start = NormalizePrice(symbol, bid - first_start_points * point);

      return PlantBox(
         symbol, lot, filters_names, filters_values,
         buy_start, sell_start,
         positions_distance_points, number_of_positions, first_start_points,
         positions_distance_slope, lot_slope,
         stop_lost_exit, box_stop_lost, target_profit_exit, box_target_profit,
         boundary_exit);
   }

   //+--------------------------------------------------------------+
   //| Close all positions and remove pending orders                  |
   //+--------------------------------------------------------------+

   void CloseAllPositionsAndRemoveOrders()
   {
      m_trade.SetExpertMagicNumber(m_magic_number);

      //--- Close positions

      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);

         if(ticket == 0)
            continue;

         if(PositionGetInteger(POSITION_MAGIC) != m_magic_number)
            continue;

         if(!m_trade.PositionClose(ticket) ||
            !TradeRequestSucceeded())
         {
            Print(
               "CBoxTrader: PositionClose failed. Ticket=",
               ticket,
               " Retcode=",
               m_trade.ResultRetcode()
            );
         }
      }

      //--- Delete all pending orders

      for(int i = OrdersTotal() - 1; i >= 0; i--)
      {
         ulong ticket = OrderGetTicket(i);

         if(ticket == 0)
            continue;

         if(OrderGetInteger(ORDER_MAGIC) != m_magic_number)
            continue;

         if(!m_trade.OrderDelete(ticket) ||
            !TradeRequestSucceeded())
         {
            Print(
               "CBoxTrader: OrderDelete failed. Ticket=",
               ticket,
               " Retcode=",
               m_trade.ResultRetcode()
            );
         }
      }

      // Boxes are deliberately NOT marked closed here.
      // OnTick will determine when all their trades are actually closed.
   }

   //+--------------------------------------------------------------+
   //| Export all boxes to CSV                                        |
   //+--------------------------------------------------------------+

   bool SaveToCsv()
   {
      if(!m_create_box_data_array)
      {
         Print("CBoxTrader: CSV export is disabled because create_box_data_array=false.");
         return false;
      }

      if(ArraySize(m_boxes) == 0)
      {
         Print("CBoxTrader: No box data to save.");
         return false;
      }

      string symbols[];

      int count = 0;

      //--- Collect unique symbols

      for(int i = 0; i < ArraySize(m_boxes); i++)
      {
         bool found = false;

         for(int j = 0; j < count; j++)
         {
            if(symbols[j] == m_boxes[i].symbol)
            {
               found = true;
               break;
            }
         }

         if(!found)
         {
            ArrayResize(symbols, count + 1);
            symbols[count] = m_boxes[i].symbol;
            count++;
         }
      }

      bool success = true;

      for(int i = 0; i < count; i++)
      {
         if(!SaveSymbolToCsv(symbols[i]))
            success = false;
      }

      return success;
   }
};

#endif // CBOXTRADER_MQH
