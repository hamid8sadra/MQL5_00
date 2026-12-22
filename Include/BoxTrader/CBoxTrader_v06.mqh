//+------------------------------------------------------------------+
//| CBoxTrader.mqh                                                   |
//| Box Trading Manager                                              |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_MQH
#define CBOXTRADER_MQH

#property strict
#property version "7.00"

#include <Trade/Trade.mqh>

//+------------------------------------------------------------------+
//| Enumerations                                                     |
//+------------------------------------------------------------------+

enum EBoxStatus
{
   BOX_STATUS_NULL = 0,
   BOX_STATUS_OPENED,
   BOX_STATUS_CLOSED_BY_STOP_LOST_EXIT,
   BOX_STATUS_CLOSED_BY_TARGET_PROFIT_EXIT,
   BOX_STATUS_CLOSED_BY_BOUNDARY_EXIT,
   BOX_STATUS_CLOSED_MANUALLY
};

enum EBoxExitMode
{
   EXIT_NULL = 0,
   EXIT_BY_STOP_LOST,
   EXIT_BY_TARGET_PROFIT,
   EXIT_BY_BOUNDARY
};

enum EBoxLevelsMode
{
   MODE_0 = 0
};

//+------------------------------------------------------------------+
//| Data structures                                                  |
//+------------------------------------------------------------------+

struct SBoxLevel
{
   double   price;
   ulong    order_ticket;
   ulong    position_id;
   double   profit;

   string   position_type;

   double   realized_profit;
   datetime execution_time;
};

struct SBoxData
{
   datetime created_time;
   datetime open_time;
   datetime close_time;

   string symbol;

   double base_lot;

   string opening_filters_names;
   string opening_filters_values;

   string closing_filters_names;
   string closing_filters_values;

   double opening_ask;
   double opening_bid;

   double closing_ask;
   double closing_bid;

   int number_of_positions;
   int first_start_points;
   int box_hight;

   bool boundary_included;

   EBoxLevelsMode levels_mode;

   double positions_distance_slope;
   double lot_slope;

   SBoxLevel levels[];

   EBoxExitMode exit_mode;

   double box_profit;
   double box_stop_lost;
   double box_target_profit;

   EBoxStatus box_status;
};

//+------------------------------------------------------------------+
//| CBoxTrader                                                       |
//+------------------------------------------------------------------+

class CBoxTrader
{
private:

   CTrade m_trade;

   int    m_magic_number;
   string m_comment;

   //--- Default settings for new boxes

   string m_default_symbol;
   double m_default_base_lot;

   string m_default_opening_filters_names;
   string m_default_closing_filters_names;

   int m_default_number_of_positions;
   int m_default_box_hight;
   int m_default_first_start_points;

   bool m_default_boundary_included;

   EBoxLevelsMode m_default_levels_mode;

   double m_default_positions_distance_slope;
   double m_default_lot_slope;

   EBoxExitMode m_default_exit_mode;

   double m_default_box_stop_lost;
   double m_default_box_target_profit;

   //--- Drawing settings

   int  m_box_levels_length;
   int  m_box_levels_width;
   int  m_box_border_width;
   int  m_box_font_size;

   bool m_draw_lines;
   bool m_show_history;

   //--- Storage
   // Index 0: pending box
   // Index 1: placed/open box
   // Index 2+: closed boxes, newest first

   SBoxData m_boxes[];

   int  m_history_size;
   int  m_capacity;

   bool m_has_pending_box;
   bool m_has_placed_box;

   //--- Incremental history tracking

   datetime m_history_from_time;
   long     m_last_deal_time_msc;
   ulong    m_last_deal_ticket;
   bool     m_history_initialized;

   //+--------------------------------------------------------------+
   //| General helpers                                               |
   //+--------------------------------------------------------------+

   double GetPoint(const string symbol)
   {
      return SymbolInfoDouble(symbol, SYMBOL_POINT);
   }

   int GetDigits(const string symbol)
   {
      return (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
   }

   double NormalizePrice(const string symbol, const double price)
   {
      return NormalizeDouble(price, GetDigits(symbol));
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

   double NormalizeLot(const string symbol, const double lot)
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

   bool TradeSucceeded()
   {
      uint code = m_trade.ResultRetcode();

      return (
         code == TRADE_RETCODE_DONE ||
         code == TRADE_RETCODE_PLACED ||
         code == TRADE_RETCODE_DONE_PARTIAL
      );
   }

   string BoxPrefix(const int index)
   {
      return StringFormat("CBT_%d_%I64d_",
                          m_magic_number,
                          (long)m_boxes[index].created_time);
   }

   datetime GetLineEndTime(const datetime start)
   {
      int seconds = PeriodSeconds(_Period);

      if(seconds <= 0)
         seconds = 60;

      return start + seconds * MathMax(1, m_box_levels_length);
   }

   //+--------------------------------------------------------------+
   //| Box initialization                                            |
   //+--------------------------------------------------------------+

   void InitializeBox(SBoxData &box)
   {
      box.created_time = 0;
      box.open_time = 0;
      box.close_time = 0;

      box.symbol = m_default_symbol;
      box.base_lot = m_default_base_lot;

      box.opening_filters_names = m_default_opening_filters_names;
      box.opening_filters_values = "";

      box.closing_filters_names = m_default_closing_filters_names;
      box.closing_filters_values = "";

      box.opening_ask = 0.0;
      box.opening_bid = 0.0;
      box.closing_ask = 0.0;
      box.closing_bid = 0.0;

      box.number_of_positions = m_default_number_of_positions;
      box.first_start_points = m_default_first_start_points;
      box.box_hight = m_default_box_hight;

      box.boundary_included = m_default_boundary_included;
      box.levels_mode = m_default_levels_mode;

      box.positions_distance_slope = m_default_positions_distance_slope;
      box.lot_slope = m_default_lot_slope;

      ArrayResize(box.levels, 0);

      box.exit_mode = m_default_exit_mode;
      box.box_profit = 0.0;
      box.box_stop_lost = m_default_box_stop_lost;
      box.box_target_profit = m_default_box_target_profit;

      box.box_status = BOX_STATUS_NULL;
   }

   bool CopyBoxData(const SBoxData &source, SBoxData &destination)
   {
      destination.created_time = source.created_time;
      destination.open_time = source.open_time;
      destination.close_time = source.close_time;

      destination.symbol = source.symbol;
      destination.base_lot = source.base_lot;

      destination.opening_filters_names = source.opening_filters_names;
      destination.opening_filters_values = source.opening_filters_values;

      destination.closing_filters_names = source.closing_filters_names;
      destination.closing_filters_values = source.closing_filters_values;

      destination.opening_ask = source.opening_ask;
      destination.opening_bid = source.opening_bid;

      destination.closing_ask = source.closing_ask;
      destination.closing_bid = source.closing_bid;

      destination.number_of_positions = source.number_of_positions;
      destination.first_start_points = source.first_start_points;
      destination.box_hight = source.box_hight;

      destination.boundary_included = source.boundary_included;
      destination.levels_mode = source.levels_mode;

      destination.positions_distance_slope = source.positions_distance_slope;
      destination.lot_slope = source.lot_slope;

      destination.exit_mode = source.exit_mode;

      destination.box_profit = source.box_profit;
      destination.box_stop_lost = source.box_stop_lost;
      destination.box_target_profit = source.box_target_profit;

      destination.box_status = source.box_status;

      int count = ArraySize(source.levels);

      if(ArrayResize(destination.levels, count) != count)
         return false;

      for(int i = 0; i < count; i++)
         destination.levels[i] = source.levels[i];

      return true;
   }

   //+--------------------------------------------------------------+
   //| Drawing                                                        |
   //+--------------------------------------------------------------+

   void DrawHorizontalLevel(const int index, const int level_index)
   {
      if(!m_draw_lines)
         return;

      SBoxLevel level = m_boxes[index].levels[level_index];

      string prefix = BoxPrefix(index);

      string line_name = prefix + "LEVEL_" +
                         IntegerToString(level_index);

      string text_name = prefix + "TEXT_" +
                         IntegerToString(level_index);

      datetime start = m_boxes[index].created_time;
      datetime end = GetLineEndTime(start);

      if(ObjectFind(0, line_name) < 0)
      {
         ObjectCreate(0, line_name, OBJ_TREND, 0,
                      start, level.price, end, level.price);
      }

      ObjectMove(0, line_name, 0, start, level.price);
      ObjectMove(0, line_name, 1, end, level.price);

      color line_color = clrGray;

      if(level.position_type == "BOUNDARY_UPPER" ||
         level.position_type == "BOUNDARY_LOWER")
         line_color = clrSilver;

      ObjectSetInteger(0, line_name, OBJPROP_COLOR, line_color);
      ObjectSetInteger(0, line_name, OBJPROP_WIDTH, m_box_levels_width);
      ObjectSetInteger(0, line_name, OBJPROP_STYLE, STYLE_DOT);
      ObjectSetInteger(0, line_name, OBJPROP_RAY_LEFT, false);
      ObjectSetInteger(0, line_name, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, line_name, OBJPROP_BACK, true);
      ObjectSetInteger(0, line_name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, line_name, OBJPROP_HIDDEN, true);

      if(ObjectFind(0, text_name) < 0)
      {
         ObjectCreate(0, text_name, OBJ_TEXT, 0,
                      start, level.price);
      }

      ObjectMove(0, text_name, 0, start, level.price);

      string text = level.position_type;

      if(level.position_type != "BOUNDARY_UPPER" &&
         level.position_type != "BOUNDARY_LOWER" &&
         level.position_type != "PRICE_ZERO")
      {
         text += " " + DoubleToString(level.profit, 2);
      }

      ObjectSetString(0, text_name, OBJPROP_TEXT, text);
      ObjectSetInteger(0, text_name, OBJPROP_COLOR, line_color);
      ObjectSetInteger(0, text_name, OBJPROP_FONTSIZE, m_box_font_size);
      ObjectSetInteger(0, text_name, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0, text_name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, text_name, OBJPROP_HIDDEN, true);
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
      ObjectSetInteger(0, vline, OBJPROP_WIDTH, m_box_border_width);
      ObjectSetInteger(0, vline, OBJPROP_BACK, true);
      ObjectSetInteger(0, vline, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, vline, OBJPROP_HIDDEN, true);

      if(ObjectFind(0, label) < 0)
      {
         ObjectCreate(0, label, OBJ_TEXT, 0,
                      start, ChartGetDouble(0, CHART_PRICE_MAX));
      }

      ObjectSetInteger(0, label, OBJPROP_COLOR, clrGray);
      ObjectSetInteger(0, label, OBJPROP_FONTSIZE, m_box_font_size);
      ObjectSetInteger(0, label, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0, label, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, label, OBJPROP_HIDDEN, true);

      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
         DrawHorizontalLevel(index, i);

      UpdateBoxVisual(index);
   }

   void UpdateBoxVisual(const int index)
   {
      if(!m_draw_lines)
         return;

      string prefix = BoxPrefix(index);

      color c = clrGray;

      if(m_boxes[index].box_profit > 0.0)
         c = clrDodgerBlue;
      else if(m_boxes[index].box_profit < 0.0)
         c = clrRed;

      string label = prefix + "LABEL";
      string vline = prefix + "VLINE";

      if(ObjectFind(0, label) >= 0)
      {
         double price = ChartGetDouble(0, CHART_PRICE_MAX);

         if(price <= 0.0)
            price = GetAsk(m_boxes[index].symbol);

         ObjectMove(0, label, 0, m_boxes[index].created_time, price);

         ObjectSetString(
            0, label, OBJPROP_TEXT,
            DoubleToString(m_boxes[index].box_profit, 2) +
            " - " + IntegerToString(m_magic_number)
         );

         ObjectSetInteger(0, label, OBJPROP_COLOR, c);
      }

      if(ObjectFind(0, vline) >= 0)
         ObjectSetInteger(0, vline, OBJPROP_COLOR, c);

      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
      {
         string name = prefix + "LEVEL_" + IntegerToString(i);
         string text_name = prefix + "TEXT_" + IntegerToString(i);

         SBoxLevel level = m_boxes[index].levels[i];

         color level_color = clrGray;

         if(level.position_type == "BOUNDARY_UPPER" ||
            level.position_type == "BOUNDARY_LOWER")
         {
            level_color = clrSilver;
         }
         else if(level.profit > 0.0)
            level_color = clrDodgerBlue;
         else if(level.profit < 0.0)
            level_color = clrRed;

         if(ObjectFind(0, name) >= 0)
            ObjectSetInteger(0, name, OBJPROP_COLOR, level_color);

         if(ObjectFind(0, text_name) >= 0)
         {
            string text = level.position_type;

            if(level.position_type != "BOUNDARY_UPPER" &&
               level.position_type != "BOUNDARY_LOWER" &&
               level.position_type != "PRICE_ZERO")
               text += " " + DoubleToString(level.profit, 2);

            ObjectSetString(0, text_name, OBJPROP_TEXT, text);
            ObjectSetInteger(0, text_name, OBJPROP_COLOR, level_color);
         }
      }
   }

   void DeleteBoxObjects(const int index)
   {
      string prefix = BoxPrefix(index);

      ObjectsDeleteAll(0, prefix);
   }

   //+--------------------------------------------------------------+
   //| Level helpers                                                  |
   //+--------------------------------------------------------------+

   int AddLevel(const int index,
                const double price,
                const string type)
   {
      int count = ArraySize(m_boxes[index].levels);

      if(ArrayResize(m_boxes[index].levels, count + 1) != count + 1)
         return -1;

      m_boxes[index].levels[count].price = price;
      m_boxes[index].levels[count].order_ticket = 0;
      m_boxes[index].levels[count].position_id = 0;
      m_boxes[index].levels[count].profit = 0.0;
      m_boxes[index].levels[count].position_type = type;
      m_boxes[index].levels[count].realized_profit = 0.0;
      m_boxes[index].levels[count].execution_time = 0;

      return count;
   }

   double GetGeometricDistance(const double height,
                               const int gaps,
                               const double slope)
   {
      if(gaps <= 0 || height <= 0.0 || slope <= 0.0)
         return 0.0;

      double sum = 0.0;
      double term = 1.0;

      for(int i = 0; i < gaps; i++)
      {
         sum += term;
         term *= slope;

         if(!MathIsValidNumber(sum) ||
            !MathIsValidNumber(term))
            return 0.0;
      }

      if(sum <= 0.0)
         return 0.0;

      return height / sum;
   }

   //+--------------------------------------------------------------+
   //| Trading helpers                                                |
   //+--------------------------------------------------------------+

   bool IsPendingOrderActive(const ulong ticket)
   {
      return ticket > 0 && OrderSelect(ticket);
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

         if((ulong)PositionGetInteger(POSITION_IDENTIFIER) == position_id &&
            PositionGetString(POSITION_SYMBOL) == symbol)
            return true;
      }

      return false;
   }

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

         if((ulong)PositionGetInteger(POSITION_IDENTIFIER) != position_id ||
            PositionGetString(POSITION_SYMBOL) != symbol)
            continue;

         return PositionGetDouble(POSITION_PROFIT) +
                PositionGetDouble(POSITION_SWAP);
      }

      return 0.0;
   }

   bool HasActiveTrades(const int index)
   {
      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
      {
         SBoxLevel level = m_boxes[index].levels[i];

         if(level.position_type == "BOUNDARY_UPPER" ||
            level.position_type == "BOUNDARY_LOWER" ||
            level.position_type == "PRICE_ZERO")
            continue;

         if(IsPendingOrderActive(level.order_ticket))
            return true;

         if(IsPositionActive(level.position_id, m_boxes[index].symbol))
            return true;
      }

      return false;
   }

   bool PlacePendingOrder(const int index,
                          const int level_index,
                          const bool is_buy,
                          const double lot)
   {
      string symbol = m_boxes[index].symbol;
      double price = m_boxes[index].levels[level_index].price;

      m_trade.SetTypeFillingBySymbol(symbol);

      bool result = is_buy
         ? m_trade.BuyStop(lot, price, symbol, 0.0, 0.0,
                           ORDER_TIME_GTC, 0, m_comment)
         : m_trade.SellStop(lot, price, symbol, 0.0, 0.0,
                            ORDER_TIME_GTC, 0, m_comment);

      if(!result || !TradeSucceeded())
         return false;

      ulong ticket = m_trade.ResultOrder();

      if(ticket == 0)
         return false;

      m_boxes[index].levels[level_index].order_ticket = ticket;

      return true;
   }

   void RollbackOrders(const int index)
   {
      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
      {
         ulong ticket = m_boxes[index].levels[i].order_ticket;

         if(ticket > 0 && OrderSelect(ticket))
         {
            m_trade.OrderDelete(ticket);

            if(!TradeSucceeded() && OrderSelect(ticket))
               Print("CBoxTrader: Rollback failed. Ticket=", ticket);
         }
      }
   }

   //+--------------------------------------------------------------+
   //| History processing                                             |
   //+--------------------------------------------------------------+

   void ApplyDeal(SBoxLevel &level,
                  const ulong order_ticket,
                  const ulong position_id,
                  const ENUM_DEAL_ENTRY entry,
                  const datetime deal_time,
                  const double profit)
   {
      if(position_id == 0)
         return;

      bool is_entry =
         entry == DEAL_ENTRY_IN ||
         entry == DEAL_ENTRY_INOUT;

      if(level.position_id == 0 &&
         is_entry &&
         level.order_ticket > 0 &&
         level.order_ticket == order_ticket)
      {
         level.position_id = position_id;
      }

      if(level.position_id != position_id)
         return;

      level.realized_profit += profit;

      if(is_entry &&
         (level.execution_time == 0 ||
          deal_time < level.execution_time))
      {
         level.execution_time = deal_time;
      }
   }

   bool ProcessNewHistoryDeals()
   {
      if(!m_has_pending_box && !m_has_placed_box)
         return true;

      datetime now = TimeCurrent();

      if(now <= 0)
         return false;

      datetime from_time = m_history_from_time;

      if(!m_history_initialized)
      {
         from_time = now;

         if(m_has_pending_box &&
            m_boxes[0].created_time < from_time)
            from_time = m_boxes[0].created_time;

         if(m_has_placed_box &&
            m_boxes[1].created_time < from_time)
            from_time = m_boxes[1].created_time;
      }

      if(from_time > now)
         from_time = now;

      if(!HistorySelect(from_time, now))
         return false;

      int total = HistoryDealsTotal();

      long newest_time = m_last_deal_time_msc;
      ulong newest_ticket = m_last_deal_ticket;

      for(int i = 0; i < total; i++)
      {
         ulong deal = HistoryDealGetTicket(i);

         if(deal == 0)
            continue;

         long time_msc = HistoryDealGetInteger(deal, DEAL_TIME_MSC);

         if(time_msc < m_last_deal_time_msc ||
            (time_msc == m_last_deal_time_msc &&
             deal <= m_last_deal_ticket))
            continue;

         if(time_msc > newest_time ||
            (time_msc == newest_time && deal > newest_ticket))
         {
            newest_time = time_msc;
            newest_ticket = deal;
         }

         ulong order_ticket =
            (ulong)HistoryDealGetInteger(deal, DEAL_ORDER);

         ulong position_id =
            (ulong)HistoryDealGetInteger(deal, DEAL_POSITION_ID);

         ENUM_DEAL_ENTRY entry =
            (ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal, DEAL_ENTRY);

         datetime deal_time =
            (datetime)HistoryDealGetInteger(deal, DEAL_TIME);

         double profit =
            HistoryDealGetDouble(deal, DEAL_PROFIT) +
            HistoryDealGetDouble(deal, DEAL_SWAP) +
            HistoryDealGetDouble(deal, DEAL_COMMISSION) +
            HistoryDealGetDouble(deal, DEAL_FEE);

         if(m_has_pending_box)
         {
            for(int j = 0; j < ArraySize(m_boxes[0].levels); j++)
            {
               ApplyDeal(m_boxes[0].levels[j],
                         order_ticket, position_id, entry,
                         deal_time, profit);
            }
         }

         if(m_has_placed_box)
         {
            for(int j = 0; j < ArraySize(m_boxes[1].levels); j++)
            {
               ApplyDeal(m_boxes[1].levels[j],
                         order_ticket, position_id, entry,
                         deal_time, profit);
            }
         }
      }

      m_last_deal_time_msc = newest_time;
      m_last_deal_ticket = newest_ticket;
      m_history_from_time = now > 0 ? now - 1 : 0;
      m_history_initialized = true;

      return true;
   }

   //+--------------------------------------------------------------+
   //| Profit and execution tracking                                  |
   //+--------------------------------------------------------------+

   void RefreshBox(const int index)
   {
      double total = 0.0;
      datetime first_execution = 0;
   
      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
      {
         if(m_boxes[index].levels[i].position_type == "BOUNDARY_UPPER" ||
            m_boxes[index].levels[i].position_type == "BOUNDARY_LOWER" ||
            m_boxes[index].levels[i].position_type == "PRICE_ZERO")
            continue;
   
         double floating = GetFloatingProfit(
            m_boxes[index].levels[i].position_id,
            m_boxes[index].symbol
         );
   
         m_boxes[index].levels[i].profit =
            m_boxes[index].levels[i].realized_profit + floating;
   
         total += m_boxes[index].levels[i].profit;
   
         if(m_boxes[index].levels[i].execution_time > 0 &&
            (first_execution == 0 ||
             m_boxes[index].levels[i].execution_time < first_execution))
         {
            first_execution = m_boxes[index].levels[i].execution_time;
         }
      }
   
      m_boxes[index].box_profit = total;
   
      if(first_execution > 0 && m_boxes[index].open_time == 0)
      {
         m_boxes[index].open_time = first_execution;
   
         string vline = BoxPrefix(index) + "VLINE";
   
         if(ObjectFind(0, vline) >= 0)
            ObjectMove(0, vline, 0, first_execution, 0);
      }
   }

   //+--------------------------------------------------------------+
   //| Closing                                                        |
   //+--------------------------------------------------------------+

   void CloseBoxTrades(const int index)
   {
      m_trade.SetExpertMagicNumber(m_magic_number);
      m_trade.SetTypeFillingBySymbol(m_boxes[index].symbol);

      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
      {
         SBoxLevel level = m_boxes[index].levels[i];

         if(level.position_type == "BOUNDARY_UPPER" ||
            level.position_type == "BOUNDARY_LOWER" ||
            level.position_type == "PRICE_ZERO")
            continue;

         if(level.order_ticket > 0 &&
            OrderSelect(level.order_ticket))
         {
            if(!m_trade.OrderDelete(level.order_ticket) ||
               !TradeSucceeded())
            {
               Print("CBoxTrader: Order deletion failed. Ticket=",
                     level.order_ticket);
            }
         }

         if(level.position_id == 0)
            continue;

         for(int p = PositionsTotal() - 1; p >= 0; p--)
         {
            ulong ticket = PositionGetTicket(p);

            if(ticket == 0)
               continue;

            if((ulong)PositionGetInteger(POSITION_IDENTIFIER) !=
               level.position_id)
               continue;

            if(PositionGetString(POSITION_SYMBOL) !=
               m_boxes[index].symbol)
               continue;

            if(!m_trade.PositionClose(ticket) || !TradeSucceeded())
            {
               Print("CBoxTrader: Position close failed. Ticket=", ticket);
            }
         }
      }
   }

   void CloseBox(const int index, const EBoxStatus reason)
   {
      if(index < 0 || index >= m_capacity)
         return;

      if(m_boxes[index].close_time > 0)
         return;

      m_boxes[index].box_status = reason;

      m_boxes[index].closing_ask = GetAsk(m_boxes[index].symbol);
      m_boxes[index].closing_bid = GetBid(m_boxes[index].symbol);

      CloseBoxTrades(index);
   }

   void MovePlacedBoxToHistory()
   {
      if(!m_has_placed_box)
         return;

      m_boxes[1].close_time = TimeCurrent();

      if(m_boxes[1].box_status == BOX_STATUS_OPENED)
         m_boxes[1].box_status = BOX_STATUS_NULL;

      m_boxes[1].closing_ask = GetAsk(m_boxes[1].symbol);
      m_boxes[1].closing_bid = GetBid(m_boxes[1].symbol);

      // Remove the oldest history record when the ring is full.
      int last = m_capacity - 1;

      if(last >= 2 && m_boxes[last].created_time > 0)
         DeleteBoxObjects(last);

      // Shift history towards the oldest position.
      for(int i = last; i > 2; i--)
      {
         CopyBoxData(m_boxes[i - 1], m_boxes[i]);
      }

      CopyBoxData(m_boxes[1], m_boxes[2]);

      // Restore the empty placed-box slot.
      InitializeBox(m_boxes[1]);

      m_has_placed_box = false;

      // Pending boxes, if any, move into the placed slot.
      if(m_has_pending_box)
      {
         CopyBoxData(m_boxes[0], m_boxes[1]);
         InitializeBox(m_boxes[0]);

         m_has_pending_box = false;
         m_has_placed_box = true;
      }
   }

   //+--------------------------------------------------------------+
   //| Planting                                                       |
   //+--------------------------------------------------------------+


   bool PlantBox()
   {
      if(m_has_pending_box || m_has_placed_box)
      {
         Print("CBoxTrader: A box is already pending or open.");
         return false;
      }
   
      if(m_boxes[0].number_of_positions <= 0 ||
         m_boxes[0].box_hight <= 0 ||
         m_boxes[0].first_start_points <= 0 ||
         m_boxes[0].base_lot <= 0.0 ||
         m_boxes[0].positions_distance_slope <= 0.0 ||
         m_boxes[0].lot_slope <= 0.0 ||
         !MathIsValidNumber(m_boxes[0].positions_distance_slope) ||
         !MathIsValidNumber(m_boxes[0].lot_slope))
      {
         Print("CBoxTrader: Invalid box parameters.");
         return false;
      }
   
      if(m_boxes[0].symbol == "")
      {
         Print("CBoxTrader: Symbol is empty.");
         return false;
      }
   
      string symbol = m_boxes[0].symbol;
   
      if(!SymbolSelect(symbol, true))
      {
         Print("CBoxTrader: Cannot select symbol ", symbol);
         return false;
      }
   
      MqlTick tick;
   
      if(!SymbolInfoTick(symbol, tick) ||
         tick.ask <= 0.0 || tick.bid <= 0.0)
      {
         Print("CBoxTrader: Invalid market prices.");
         return false;
      }
   
      double point = GetPoint(symbol);
      double tick_size = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
   
      if(point <= 0.0)
         return false;
   
      if(tick_size <= 0.0)
         tick_size = point;
   
      long stops_level =
         SymbolInfoInteger(symbol, SYMBOL_TRADE_STOPS_LEVEL);
   
      double min_distance = stops_level * point;
   
      m_boxes[0].created_time = TimeCurrent();
      m_boxes[0].opening_ask = NormalizePrice(symbol, tick.ask);
      m_boxes[0].opening_bid = NormalizePrice(symbol, tick.bid);
      m_boxes[0].open_time = 0;
      m_boxes[0].close_time = 0;
      m_boxes[0].box_profit = 0.0;
      m_boxes[0].box_status = BOX_STATUS_OPENED;
   
      double upper_start =
         tick.ask + m_boxes[0].first_start_points * point;
   
      double lower_start =
         tick.bid - m_boxes[0].first_start_points * point;
   
      int tradable_count = m_boxes[0].number_of_positions;
   
      if(m_boxes[0].boundary_included)
         tradable_count++;
   
      int gaps = m_boxes[0].number_of_positions;
   
      double initial_distance = GetGeometricDistance(
         m_boxes[0].box_hight * point,
         gaps,
         m_boxes[0].positions_distance_slope
      );
   
      if(initial_distance < tick_size - point * 0.1)
      {
         Print("CBoxTrader: Calculated spacing is smaller than tick size.");
         return false;
      }
   
      double buy_price = upper_start;
      double sell_price = lower_start;
   
      bool success = true;
   
      m_trade.SetExpertMagicNumber(m_magic_number);
      m_trade.SetDeviationInPoints(20);
      m_trade.SetTypeFillingBySymbol(symbol);
   
      for(int i = 0; i < tradable_count; i++)
      {
         if(i > 0)
         {
            double distance = initial_distance *
               MathPow(m_boxes[0].positions_distance_slope, i - 1);
   
            if(!MathIsValidNumber(distance) || distance <= 0.0)
            {
               success = false;
               break;
            }
   
            buy_price += distance;
            sell_price -= distance;
   
            buy_price = NormalizePrice(symbol, buy_price);
            sell_price = NormalizePrice(symbol, sell_price);
         }
   
         double raw_lot = m_boxes[0].base_lot *
            MathPow(m_boxes[0].lot_slope, i);
   
         if(!MathIsValidNumber(raw_lot) || raw_lot <= 0.0)
            continue;
   
         double lot = NormalizeLot(symbol, raw_lot);
   
         if(lot <= 0.0)
            continue;
   
         if(buy_price >= tick.ask + min_distance - point * 0.1)
         {
            int b = AddLevel(0, buy_price, "BUY_STOP");
   
            if(b < 0 || !PlacePendingOrder(0, b, true, lot))
            {
               success = false;
               break;
            }
         }
   
         if(sell_price <= tick.bid - min_distance + point * 0.1)
         {
            int s = AddLevel(0, sell_price, "SELL_STOP");
   
            if(s < 0 || !PlacePendingOrder(0, s, false, lot))
            {
               success = false;
               break;
            }
         }
      }
   
      if(!success)
      {
         RollbackOrders(0);
   
         if(HasActiveTrades(0))
         {
            m_has_pending_box = true;
            DrawBox(0);
   
            Print("CBoxTrader: Partial placement remains active. "
                  "Another box cannot be planted.");
         }
         else
         {
            InitializeBox(m_boxes[0]);
         }
   
         return false;
      }
   
      double boundary_upper = buy_price;
      double boundary_lower = sell_price;
   
      if(!m_boxes[0].boundary_included)
      {
         double extra_distance = initial_distance *
            MathPow(m_boxes[0].positions_distance_slope,
                    m_boxes[0].number_of_positions - 1);
   
         boundary_upper = NormalizePrice(
            symbol, buy_price + extra_distance);
   
         boundary_lower = NormalizePrice(
            symbol, sell_price - extra_distance);
      }
   
      int upper_index = AddLevel(
         0, boundary_upper, "BOUNDARY_UPPER");
   
      int lower_index = AddLevel(
         0, boundary_lower, "BOUNDARY_LOWER");
   
      if(upper_index < 0 || lower_index < 0)
      {
         RollbackOrders(0);
   
         if(HasActiveTrades(0))
            m_has_pending_box = true;
         else
            InitializeBox(m_boxes[0]);
   
         return false;
      }
   
      bool has_order = false;
   
      for(int i = 0; i < ArraySize(m_boxes[0].levels); i++)
      {
         if(m_boxes[0].levels[i].position_type == "BUY_STOP" ||
            m_boxes[0].levels[i].position_type == "SELL_STOP")
         {
            has_order = true;
            break;
         }
      }
   
      if(!has_order)
      {
         InitializeBox(m_boxes[0]);
         Print("CBoxTrader: No valid orders could be placed.");
         return false;
      }
   
      m_has_placed_box = true;
   
      CopyBoxData(m_boxes[0], m_boxes[1]);
      InitializeBox(m_boxes[0]);
   
      m_has_pending_box = false;
   
      DrawBox(1);
   
      return true;
   }


   //+--------------------------------------------------------------+
   //| Process one box                                                |
   //+--------------------------------------------------------------+

   void ProcessBox(const int index)
{
   if(index != 0 && index != 1)
      return;

   if(index == 0 && !m_has_pending_box)
      return;

   if(index == 1 && !m_has_placed_box)
      return;

   int box_index = index;

   RefreshBox(box_index);

   if(m_boxes[box_index].exit_mode == EXIT_BY_STOP_LOST &&
      m_boxes[box_index].box_stop_lost > 0.0 &&
      m_boxes[box_index].box_profit <
         -m_boxes[box_index].box_stop_lost)
   {
      CloseBox(box_index, BOX_STATUS_CLOSED_BY_STOP_LOST_EXIT);
   }
   else if(m_boxes[box_index].exit_mode == EXIT_BY_TARGET_PROFIT &&
           m_boxes[box_index].box_target_profit > 0.0 &&
           m_boxes[box_index].box_profit >=
              m_boxes[box_index].box_target_profit)
   {
      CloseBox(box_index, BOX_STATUS_CLOSED_BY_TARGET_PROFIT_EXIT);
   }
   else if(m_boxes[box_index].exit_mode == EXIT_BY_BOUNDARY)
   {
      double ask = GetAsk(m_boxes[box_index].symbol);
      double bid = GetBid(m_boxes[box_index].symbol);

      double upper = 0.0;
      double lower = 0.0;

      for(int i = 0; i < ArraySize(m_boxes[box_index].levels); i++)
      {
         if(m_boxes[box_index].levels[i].position_type == "BOUNDARY_UPPER")
            upper = m_boxes[box_index].levels[i].price;

         if(m_boxes[box_index].levels[i].position_type == "BOUNDARY_LOWER")
            lower = m_boxes[box_index].levels[i].price;
      }

      if((upper > 0.0 && ask >= upper) ||
         (lower > 0.0 && bid <= lower))
      {
         CloseBox(box_index, BOX_STATUS_CLOSED_BY_BOUNDARY_EXIT);
      }
   }

   if(m_boxes[box_index].box_status != BOX_STATUS_OPENED &&
      m_boxes[box_index].box_status != BOX_STATUS_NULL)
   {
      CloseBoxTrades(box_index);
   }

   UpdateBoxVisual(box_index);

   if(!HasActiveTrades(box_index))
   {
      if(box_index == 0)
      {
         m_boxes[0].close_time = TimeCurrent();

         if(m_boxes[0].box_status == BOX_STATUS_OPENED)
            m_boxes[0].box_status = BOX_STATUS_NULL;

         CopyBoxData(m_boxes[0], m_boxes[1]);
         InitializeBox(m_boxes[0]);

         m_has_pending_box = false;
         m_has_placed_box = true;

         box_index = 1;
      }

      if(box_index == 1)
         MovePlacedBoxToHistory();
   }
}

   //+--------------------------------------------------------------+
   //| History visibility                                             |
   //+--------------------------------------------------------------+

   void UpdateHistoryVisibility()
   {
      for(int i = 2; i < m_capacity; i++)
      {
         if(m_boxes[i].created_time == 0)
            continue;

         if(m_show_history && m_draw_lines)
         {
            DrawBox(i);
         }
         else
         {
            DeleteBoxObjects(i);
         }
      }
   }

public:

   //+--------------------------------------------------------------+
   //| Constructor                                                    |
   //+--------------------------------------------------------------+

   CBoxTrader()
   {
      m_magic_number = 0;
      m_comment = "";

      m_default_symbol = _Symbol;
      m_default_base_lot = 0.1;

      m_default_opening_filters_names = "";
      m_default_closing_filters_names = "";

      m_default_number_of_positions = 5;
      m_default_box_hight = 400;
      m_default_first_start_points = 100;

      m_default_boundary_included = true;
      m_default_levels_mode = MODE_0;

      m_default_positions_distance_slope = 1.0;
      m_default_lot_slope = 1.0;

      m_default_exit_mode = EXIT_BY_BOUNDARY;

      m_default_box_stop_lost = 0.0;
      m_default_box_target_profit = 0.0;

      m_box_levels_length = 30;
      m_box_levels_width = 1;
      m_box_border_width = 1;
      m_box_font_size = 8;

      m_draw_lines = true;
      m_show_history = true;

      m_history_size = 10;
      m_capacity = 12;

      m_has_pending_box = false;
      m_has_placed_box = false;

      m_history_from_time = 0;
      m_last_deal_time_msc = 0;
      m_last_deal_ticket = 0;
      m_history_initialized = false;

      ArrayResize(m_boxes, m_capacity);

      for(int i = 0; i < m_capacity; i++)
         InitializeBox(m_boxes[i]);
   }

   ~CBoxTrader()
   {
   }

   //+--------------------------------------------------------------+
   //| Initialization                                                 |
   //+--------------------------------------------------------------+

   void OnCreate(
      const int magic_number,
      const string comment = "",
      const int box_levels_length = 30,
      const int box_levels_width = 1,
      const int box_border_width = 1,
      const int box_font_size = 8,
      const bool draw_lines = true,
      const bool show_history = true,
      const int history_size = 10,

      string symbol = "",
      double base_lot = 0.1,
      string opening_filters_names = "",
      string closing_filters_names = "",
      int number_of_positions = 5,
      int box_hight = 400,
      int first_start_points = 100,
      bool boundary_included = true,
      EBoxLevelsMode levels_mode = MODE_0,
      double positions_distance_slope = 1.0,
      double lot_slope = 1.0,
      EBoxExitMode exit_mode = EXIT_BY_BOUNDARY,
      double box_stop_lost = 0.0,
      double box_target_profit = 0.0
   )
   {
      m_magic_number = magic_number;

      m_comment = comment == ""
                  ? IntegerToString(magic_number)
                  : comment;

      m_box_levels_length = MathMax(1, box_levels_length);
      m_box_levels_width = MathMax(1, box_levels_width);
      m_box_border_width = MathMax(1, box_border_width);
      m_box_font_size = MathMax(1, box_font_size);

      m_draw_lines = draw_lines;
      m_show_history = show_history;

      m_history_size = MathMax(1, history_size);
      m_capacity = m_history_size + 2;

      ArrayResize(m_boxes, m_capacity);

      for(int i = 0; i < m_capacity; i++)
         InitializeBox(m_boxes[i]);

      m_default_symbol = symbol == "" ? _Symbol : symbol;
      m_default_base_lot = base_lot;

      m_default_opening_filters_names = opening_filters_names;
      m_default_closing_filters_names = closing_filters_names;

      m_default_number_of_positions = number_of_positions;
      m_default_box_hight = box_hight;
      m_default_first_start_points = first_start_points;

      m_default_boundary_included = boundary_included;
      m_default_levels_mode = levels_mode;

      m_default_positions_distance_slope = positions_distance_slope;
      m_default_lot_slope = lot_slope;

      m_default_exit_mode = exit_mode;

      m_default_box_stop_lost = box_stop_lost;
      m_default_box_target_profit = box_target_profit;

      m_trade.SetExpertMagicNumber(m_magic_number);
      m_trade.SetDeviationInPoints(20);
      m_trade.LogLevel(LOG_LEVEL_ERRORS);

      m_has_pending_box = false;
      m_has_placed_box = false;
   }

   //+--------------------------------------------------------------+
   //| Tick                                                           |
   //+--------------------------------------------------------------+

   void OnTick()
   {
      if(!m_has_pending_box && !m_has_placed_box)
         return;

      if(!ProcessNewHistoryDeals())
         return;

      // The pending slot is processed independently.
      if(m_has_pending_box)
         ProcessBox(0);

      if(m_has_placed_box)
         ProcessBox(1);
   }

   //+--------------------------------------------------------------+
   //| Plant positions                                                |
   //+--------------------------------------------------------------+

   bool PlantPositions()
   {
      if(m_has_pending_box || m_has_placed_box)
      {
         Print("CBoxTrader: Cannot plant another box while a box is active.");
         return false;
      }

      InitializeBox(m_boxes[0]);

      return PlantBox();
   }

   //+--------------------------------------------------------------+
   //| Box data access                                                |
   //+--------------------------------------------------------------+

   // index 0: pending box
   // index 1: placed/open box
   // index 2: newest closed box

   bool GetBoxData(const int index, SBoxData &data)
   {
      if(index < 0 || index >= m_capacity)
         return false;

      if(index == 0 && !m_has_pending_box)
         return false;

      if(index == 1 && !m_has_placed_box)
         return false;

      if(index >= 2 && m_boxes[index].created_time == 0)
         return false;

      return CopyBoxData(m_boxes[index], data);
   }

   bool GetBoxDataArray(SBoxData &data[])
   {
      int count = 0;

      if(m_has_pending_box)
         count++;

      if(m_has_placed_box)
         count++;

      for(int i = 2; i < m_capacity; i++)
      {
         if(m_boxes[i].created_time > 0)
            count++;
      }

      if(ArrayResize(data, count) != count)
         return false;

      int destination = 0;

      if(m_has_pending_box)
      {
         CopyBoxData(m_boxes[0], data[destination]);
         destination++;
      }

      if(m_has_placed_box)
      {
         CopyBoxData(m_boxes[1], data[destination]);
         destination++;
      }

      for(int i = 2; i < m_capacity; i++)
      {
         if(m_boxes[i].created_time == 0)
            continue;

         CopyBoxData(m_boxes[i], data[destination]);
         destination++;
      }

      return count > 0;
   }

   //+--------------------------------------------------------------+
   //| Drawing setters/getters                                        |
   //+--------------------------------------------------------------+

   void SetBoxLevelsLength(const int value)
   {
      m_box_levels_length = MathMax(1, value);
      UpdateHistoryVisibility();
   }

   int GetBoxLevelsLength()
   {
      return m_box_levels_length;
   }

   void SetBoxLevelsWidth(const int value)
   {
      m_box_levels_width = MathMax(1, value);
      UpdateHistoryVisibility();
   }

   int GetBoxLevelsWidth()
   {
      return m_box_levels_width;
   }

   void SetBoxBorderWidth(const int value)
   {
      m_box_border_width = MathMax(1, value);
      UpdateHistoryVisibility();
   }

   int GetBoxBorderWidth()
   {
      return m_box_border_width;
   }

   void SetBoxFontSize(const int value)
   {
      m_box_font_size = MathMax(1, value);
      UpdateHistoryVisibility();
   }

   int GetBoxFontSize()
   {
      return m_box_font_size;
   }

   void SetDrawLines(const bool value)
   {
      m_draw_lines = value;

      if(!value)
      {
         for(int i = 0; i < m_capacity; i++)
         {
            if(m_boxes[i].created_time > 0)
               DeleteBoxObjects(i);
         }
      }
      else
      {
         if(m_has_pending_box)
            DrawBox(0);

         if(m_has_placed_box)
            DrawBox(1);

         UpdateHistoryVisibility();
      }
   }

   bool GetDrawLines()
   {
      return m_draw_lines;
   }

   void SetShowHistory(const bool value)
   {
      m_show_history = value;
      UpdateHistoryVisibility();
   }

   bool GetShowHistory()
   {
      return m_show_history;
   }

   //+--------------------------------------------------------------+
   //| Pending box settings                                           |
   //+--------------------------------------------------------------+

   void SetBaseLot(const double value)
   {
      if(value > 0.0)
         m_default_base_lot = value;
   }

   double GetBaseLot()
   {
      return m_default_base_lot;
   }

   void SetOpeningFiltersNames(const string value)
   {
      m_default_opening_filters_names = value;

      if(m_has_pending_box)
         m_boxes[0].opening_filters_names = value;

      if(m_has_placed_box)
         m_boxes[1].opening_filters_names = value;
   }

   string GetOpeningFiltersNames()
   {
      return m_default_opening_filters_names;
   }

   void SetOpeningFiltersValues(const string value)
   {
      if(m_has_pending_box)
         m_boxes[0].opening_filters_values = value;

      if(m_has_placed_box)
         m_boxes[1].opening_filters_values = value;
   }

   string GetOpeningFiltersValues()
   {
      if(m_has_pending_box)
         return m_boxes[0].opening_filters_values;

      if(m_has_placed_box)
         return m_boxes[1].opening_filters_values;

      return "";
   }

   void SetClosingFiltersNames(const string value)
   {
      m_default_closing_filters_names = value;

      if(m_has_pending_box)
         m_boxes[0].closing_filters_names = value;
   }

   string GetClosingFiltersNames()
   {
      return m_default_closing_filters_names;
   }

   void SetClosingFiltersValues(const string value)
   {
      if(m_has_pending_box)
         m_boxes[0].closing_filters_values = value;
   }

   string GetClosingFiltersValues()
   {
      if(m_has_pending_box)
         return m_boxes[0].closing_filters_values;

      return "";
   }

   void SetNumberOfPositions(const int value)
   {
      if(value > 0)
         m_default_number_of_positions = value;
   }

   int GetNumberOfPositions()
   {
      return m_default_number_of_positions;
   }

   void SetBoxHight(const int value)
   {
      if(value > 0)
         m_default_box_hight = value;
   }

   int GetBoxHight()
   {
      return m_default_box_hight;
   }

   void SetFirstStartPoints(const int value)
   {
      if(value > 0)
         m_default_first_start_points = value;
   }

   int GetFirstStartPoints()
   {
      return m_default_first_start_points;
   }

   void SetBoundaryIncluded(const bool value)
   {
      m_default_boundary_included = value;
   }

   bool GetBoundaryIncluded()
   {
      return m_default_boundary_included;
   }

   void SetLevelsMode(const EBoxLevelsMode value)
   {
      m_default_levels_mode = value;
   }

   EBoxLevelsMode GetLevelsMode()
   {
      return m_default_levels_mode;
   }

   void SetPositionsDistanceSlope(const double value)
   {
      if(value > 0.0 && MathIsValidNumber(value))
         m_default_positions_distance_slope = value;
   }

   double GetPositionsDistanceSlope()
   {
      return m_default_positions_distance_slope;
   }

   void SetLotSlope(const double value)
   {
      if(value > 0.0 && MathIsValidNumber(value))
         m_default_lot_slope = value;
   }

   double GetLotSlope()
   {
      return m_default_lot_slope;
   }

   //+--------------------------------------------------------------+
   //| Exit settings                                                  |
   //+--------------------------------------------------------------+

   void SetExitMode(const EBoxExitMode value)
   {
      m_default_exit_mode = value;

      if(m_has_pending_box)
         m_boxes[0].exit_mode = value;

      if(m_has_placed_box)
         m_boxes[1].exit_mode = value;
   }

   EBoxExitMode GetExitMode()
   {
      return m_default_exit_mode;
   }

   void SetBoxStopLost(const double value)
   {
      if(value < 0.0)
         return;

      m_default_box_stop_lost = value;

      if(m_has_pending_box)
         m_boxes[0].box_stop_lost = value;

      if(m_has_placed_box)
         m_boxes[1].box_stop_lost = value;
   }

   double GetBoxStopLost()
   {
      return m_default_box_stop_lost;
   }

   void SetBoxTargetProfit(const double value)
   {
      if(value < 0.0)
         return;

      m_default_box_target_profit = value;

      if(m_has_pending_box)
         m_boxes[0].box_target_profit = value;

      if(m_has_placed_box)
         m_boxes[1].box_target_profit = value;
   }

   double GetBoxTargetProfit()
   {
      return m_default_box_target_profit;
   }

   //+--------------------------------------------------------------+
   //| Active box controls                                            |
   //+--------------------------------------------------------------+

   bool CloseCurrentBox()
   {
      if(m_has_pending_box)
      {
         CloseBox(0, BOX_STATUS_CLOSED_MANUALLY);
         return true;
      }

      if(m_has_placed_box)
      {
         CloseBox(1, BOX_STATUS_CLOSED_MANUALLY);
         return true;
      }

      return false;
   }

   void CloseAllPositionsAndRemoveOrders()
   {
      if(m_has_pending_box)
         CloseBox(0, BOX_STATUS_CLOSED_MANUALLY);

      if(m_has_placed_box)
         CloseBox(1, BOX_STATUS_CLOSED_MANUALLY);

      m_trade.SetExpertMagicNumber(m_magic_number);

      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);

         if(ticket == 0)
            continue;

         if(PositionGetInteger(POSITION_MAGIC) != m_magic_number)
            continue;

         if(!m_trade.PositionClose(ticket) || !TradeSucceeded())
         {
            Print("CBoxTrader: Failed to close position ", ticket);
         }
      }

      for(int i = OrdersTotal() - 1; i >= 0; i--)
      {
         ulong ticket = OrderGetTicket(i);

         if(ticket == 0)
            continue;

         if(OrderGetInteger(ORDER_MAGIC) != m_magic_number)
            continue;

         if(!m_trade.OrderDelete(ticket) || !TradeSucceeded())
         {
            Print("CBoxTrader: Failed to delete order ", ticket);
         }
      }
   }

   //+--------------------------------------------------------------+
   //| Manual closing filter values                                  |
   //+--------------------------------------------------------------+

   bool SetClosingFiltersValuesForPlacedBox(const string value)
   {
      if(!m_has_placed_box)
         return false;

      m_boxes[1].closing_filters_values = value;
      return true;
   }

   //+--------------------------------------------------------------+
   //| CSV export                                                      |
   //+--------------------------------------------------------------+

   string JoinLevelPrices(const int index)
   {
      string result = "";
      int digits = GetDigits(m_boxes[index].symbol);

      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
      {
         if(i > 0)
            result += ",";

         result += DoubleToString(
            m_boxes[index].levels[i].price, digits);
      }

      return result;
   }

   string JoinLevelProfits(const int index)
   {
      string result = "";

      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
      {
         if(i > 0)
            result += ",";

         result += DoubleToString(
            m_boxes[index].levels[i].profit, 2);
      }

      return result;
   }

   string JoinLevelTypes(const int index)
   {
      string result = "";

      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
      {
         if(i > 0)
            result += ",";

         result += m_boxes[index].levels[i].position_type;
      }

      return result;
   }

   string StatusToString(const EBoxStatus status)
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

         case BOX_STATUS_CLOSED_MANUALLY:
            return "closed_manually";

         default:
            return "null";
      }
   }

bool SaveToCsv()
{
   int count = 0;

   for(int i = 2; i < m_capacity; i++)
   {
      if(m_boxes[i].created_time > 0)
         count++;
   }

   if(count == 0)
   {
      Print("CBoxTrader: No closed box history to export.");
      return false;
   }

   string filename = StringFormat(
      "BoxData_%d_%s.csv",
      m_magic_number,
      m_default_symbol
   );

   int handle = FileOpen(
      filename,
      FILE_WRITE | FILE_CSV | FILE_ANSI,
      ','
   );

   if(handle == INVALID_HANDLE)
   {
      Print("CBoxTrader: FileOpen failed. Error=", GetLastError());
      return false;
   }

   FileWrite(
      handle,
      "created_time",
      "open_time",
      "close_time",
      "symbol",
      "box_profit",
      "opening_ask",
      "opening_bid",
      "closing_ask",
      "closing_bid",
      "base_lot",
      "opening_filters_names",
      "opening_filters_values",
      "closing_filters_names",
      "closing_filters_values",
      "number_of_positions",
      "first_start_points",
      "box_hight",
      "boundary_included",
      "levels_mode",
      "positions_distance_slope",
      "lot_slope",
      "exit_mode",
      "box_stop_lost",
      "box_target_profit",
      "box_status",
      "level_prices",
      "level_types",
      "level_profits"
   );

   for(int i = 2; i < m_capacity; i++)
   {
      if(m_boxes[i].created_time == 0)
         continue;

      FileWrite(
         handle,
         TimeToString(m_boxes[i].created_time, TIME_DATE | TIME_SECONDS),

         m_boxes[i].open_time == 0 ? "" :
         TimeToString(m_boxes[i].open_time, TIME_DATE | TIME_SECONDS),

         m_boxes[i].close_time == 0 ? "" :
         TimeToString(m_boxes[i].close_time, TIME_DATE | TIME_SECONDS),

         m_boxes[i].symbol,
         DoubleToString(m_boxes[i].box_profit, 2),

         DoubleToString(m_boxes[i].opening_ask, GetDigits(m_boxes[i].symbol)),
         DoubleToString(m_boxes[i].opening_bid, GetDigits(m_boxes[i].symbol)),

         DoubleToString(m_boxes[i].closing_ask, GetDigits(m_boxes[i].symbol)),
         DoubleToString(m_boxes[i].closing_bid, GetDigits(m_boxes[i].symbol)),

         DoubleToString(m_boxes[i].base_lot, 4),

         m_boxes[i].opening_filters_names,
         m_boxes[i].opening_filters_values,

         m_boxes[i].closing_filters_names,
         m_boxes[i].closing_filters_values,

         m_boxes[i].number_of_positions,
         m_boxes[i].first_start_points,
         m_boxes[i].box_hight,

         m_boxes[i].boundary_included,
         (int)m_boxes[i].levels_mode,

         DoubleToString(m_boxes[i].positions_distance_slope, 8),
         DoubleToString(m_boxes[i].lot_slope, 8),

         (int)m_boxes[i].exit_mode,

         DoubleToString(m_boxes[i].box_stop_lost, 2),
         DoubleToString(m_boxes[i].box_target_profit, 2),

         StatusToString(m_boxes[i].box_status),

         JoinLevelPrices(i),
         JoinLevelTypes(i),
         JoinLevelProfits(i)
      );
   }

   FileClose(handle);

   Print("CBoxTrader: Saved ", filename);

   return true;
}

};

#endif // CBOXTRADER_MQH