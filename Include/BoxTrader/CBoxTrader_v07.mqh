//+------------------------------------------------------------------+
//| CBoxTrader_v07.mqh                                               |
//| Box Trading Manager - public facade                              |
//|                                                                  |
//| Storage layout:                                                  |
//|   slot 0      pending box (being planted / partially placed)      |
//|   slot 1      placed or open box                                  |
//|   slot 2..n+1 closed boxes, newest first                          |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_MQH
#define CBOXTRADER_MQH

#property strict
#property version "7.01"

#include <Trade/Trade.mqh>

#include "Core/BoxTypes.mqh"
#include "Core/CBoxMarket.mqh"
#include "Core/CBoxLayout.mqh"
#include "Core/CBoxPainter.mqh"
#include "Core/CBoxDealFeed.mqh"
#include "Core/CBoxCsv.mqh"

class CBoxTrader
{
private:

   CTrade       m_trade;
   CBoxPainter  m_painter;
   CBoxDealFeed m_feed;

   int          m_magic_number;
   string       m_comment;

   //--- Defaults applied to every new box

   string m_default_symbol;
   double m_default_base_lot;

   string m_default_opening_filters_names;
   string m_default_closing_filters_names;

   int    m_default_number_of_positions;
   int    m_default_movement_points;
   int    m_default_noise_points;

   EBoxLevelsMode m_default_levels_mode;

   double m_default_positions_distance_slope;
   double m_default_lot_slope;

   EBoxExitMode m_default_exit_mode;

   double m_default_box_stop_lost;
   double m_default_box_target_profit;

   //--- Storage

   SBoxData m_boxes[];

   int  m_history_size;
   int  m_capacity;

   bool m_has_pending_box;
   bool m_has_placed_box;

   bool m_show_history;

   //+--------------------------------------------------------------+
   //| Box data helpers                                             |
   //+--------------------------------------------------------------+

   void InitializeBox(SBoxData &box)
   {
      box.created_time = 0;
      box.open_time    = 0;
      box.close_time   = 0;

      box.symbol   = m_default_symbol;
      box.base_lot = m_default_base_lot;

      box.opening_filters_names  = m_default_opening_filters_names;
      box.opening_filters_values = "";

      box.closing_filters_names  = m_default_closing_filters_names;
      box.closing_filters_values = "";

      box.opening_ask = 0.0;
      box.opening_bid = 0.0;
      box.closing_ask = 0.0;
      box.closing_bid = 0.0;

      box.number_of_positions = m_default_number_of_positions;
      box.noise_points        = m_default_noise_points;
      box.movement_points     = m_default_movement_points;

      box.levels_mode       = m_default_levels_mode;

      box.positions_distance_slope = m_default_positions_distance_slope;
      box.lot_slope                = m_default_lot_slope;

      ArrayResize(box.levels, 0);

      box.exit_mode         = m_default_exit_mode;
      box.box_profit        = 0.0;
      box.box_profit_max    = 0.0;
      box.box_profit_min    = 0.0;
      box.box_stop_lost     = m_default_box_stop_lost;
      box.box_target_profit = m_default_box_target_profit;

      box.box_status = BOX_STATUS_NULL;
   }

   bool CopyBoxData(const SBoxData &source, SBoxData &destination)
   {
      destination.created_time = source.created_time;
      destination.open_time    = source.open_time;
      destination.close_time   = source.close_time;

      destination.symbol   = source.symbol;
      destination.base_lot = source.base_lot;

      destination.opening_filters_names  = source.opening_filters_names;
      destination.opening_filters_values = source.opening_filters_values;

      destination.closing_filters_names  = source.closing_filters_names;
      destination.closing_filters_values = source.closing_filters_values;

      destination.opening_ask = source.opening_ask;
      destination.opening_bid = source.opening_bid;

      destination.closing_ask = source.closing_ask;
      destination.closing_bid = source.closing_bid;

      destination.number_of_positions = source.number_of_positions;
      destination.noise_points        = source.noise_points;
      destination.movement_points     = source.movement_points;

      destination.levels_mode       = source.levels_mode;

      destination.positions_distance_slope =
         source.positions_distance_slope;

      destination.lot_slope = source.lot_slope;

      destination.exit_mode = source.exit_mode;

      destination.box_profit        = source.box_profit;
      destination.box_profit_max    = source.box_profit_max;
      destination.box_profit_min    = source.box_profit_min;
      destination.box_stop_lost     = source.box_stop_lost;
      destination.box_target_profit = source.box_target_profit;

      destination.box_status = source.box_status;

      int count = ArraySize(source.levels);

      if(ArrayResize(destination.levels, count) != count)
         return false;

      for(int i = 0; i < count; i++)
         destination.levels[i] = source.levels[i];

      return true;
   }

   int AddLevel(const int index,
                const double price,
                const EBoxLevelType type)
   {
      int count = ArraySize(m_boxes[index].levels);

      if(ArrayResize(m_boxes[index].levels, count + 1) != count + 1)
         return -1;

      m_boxes[index].levels[count].price           = price;
      m_boxes[index].levels[count].order_ticket    = 0;
      m_boxes[index].levels[count].position_id     = 0;
      m_boxes[index].levels[count].profit          = 0.0;
      m_boxes[index].levels[count].type            = type;
      m_boxes[index].levels[count].position_type   =
         BoxLevelTypeName(type);
      m_boxes[index].levels[count].realized_profit = 0.0;
      m_boxes[index].levels[count].execution_time  = 0;

      return count;
   }

   //+--------------------------------------------------------------+
   //| Trade helpers                                                |
   //+--------------------------------------------------------------+

   bool TradeSucceeded()
   {
      uint code = m_trade.ResultRetcode();

      return (code == TRADE_RETCODE_DONE ||
              code == TRADE_RETCODE_PLACED ||
              code == TRADE_RETCODE_DONE_PARTIAL);
   }

   bool IsPendingOrderActive(const ulong ticket)
   {
      return (ticket > 0 && OrderSelect(ticket));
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

         if((ulong)PositionGetInteger(POSITION_IDENTIFIER) ==
            position_id &&
            PositionGetString(POSITION_SYMBOL) == symbol)
         {
            return true;
         }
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

         if((ulong)PositionGetInteger(POSITION_IDENTIFIER) !=
            position_id ||
            PositionGetString(POSITION_SYMBOL) != symbol)
         {
            continue;
         }

         return PositionGetDouble(POSITION_PROFIT) +
                PositionGetDouble(POSITION_SWAP);
      }

      return 0.0;
   }

   bool HasActiveTrades(const int index)
   {
      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
      {
         if(!BoxLevelIsTradable(m_boxes[index].levels[i]))
            continue;

         if(IsPendingOrderActive(m_boxes[index].levels[i].order_ticket))
            return true;

         if(IsPositionActive(m_boxes[index].levels[i].position_id,
                             m_boxes[index].symbol))
         {
            return true;
         }
      }

      return false;
   }

   //--- Safety net for the price-driven market entries: a freshly filled
   //--- position may not be bound to its level yet, because the deal feed
   //--- runs on the next tick. Any live position of this program means the
   //--- box must stay tracked instead of being discarded.
   bool HasMagicPositions()
   {
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);

         if(ticket == 0)
            continue;

         if(PositionGetInteger(POSITION_MAGIC) == m_magic_number)
            return true;
      }

      return false;
   }

   bool PlacePendingOrder(const int index,
                          const int level_index,
                          const bool is_buy,
                          const bool is_limit,
                          const double lot)
   {
      string symbol = m_boxes[index].symbol;
      double price  = m_boxes[index].levels[level_index].price;

      m_trade.SetTypeFillingBySymbol(symbol);

      bool result = false;

      if(is_buy)
      {
         result = is_limit
            ? m_trade.BuyLimit(lot, price, symbol, 0.0, 0.0,
                               ORDER_TIME_GTC, 0, m_comment)
            : m_trade.BuyStop(lot, price, symbol, 0.0, 0.0,
                              ORDER_TIME_GTC, 0, m_comment);
      }
      else
      {
         result = is_limit
            ? m_trade.SellLimit(lot, price, symbol, 0.0, 0.0,
                                ORDER_TIME_GTC, 0, m_comment)
            : m_trade.SellStop(lot, price, symbol, 0.0, 0.0,
                               ORDER_TIME_GTC, 0, m_comment);
      }

      if(!result || !TradeSucceeded())
         return false;

      ulong ticket = m_trade.ResultOrder();

      if(ticket == 0)
         return false;

      m_boxes[index].levels[level_index].order_ticket = ticket;

      return true;
   }

   //--- Enters immediately because the level was inside the market/noise
   //--- band and could not be placed as a pending order. The order ticket is
   //--- kept so the deal feed can bind the resulting position to the level.
   bool PlaceMarketOrder(const int index,
                         const int level_index,
                         const bool is_buy,
                         const double lot)
   {
      string symbol = m_boxes[index].symbol;

      m_trade.SetTypeFillingBySymbol(symbol);

      bool result = is_buy
         ? m_trade.Buy(lot, symbol, 0.0, 0.0, 0.0, m_comment)
         : m_trade.Sell(lot, symbol, 0.0, 0.0, 0.0, m_comment);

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

         if(ticket == 0 || !OrderSelect(ticket))
            continue;

         m_trade.OrderDelete(ticket);

         if(!TradeSucceeded() && OrderSelect(ticket))
            Print("CBoxTrader: Rollback failed. Ticket=", ticket);
      }
   }

   void CloseBoxTrades(const int index)
   {
      m_trade.SetExpertMagicNumber(m_magic_number);
      m_trade.SetTypeFillingBySymbol(m_boxes[index].symbol);

      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
      {
         if(!BoxLevelIsTradable(m_boxes[index].levels[i]))
            continue;

         ulong order_ticket = m_boxes[index].levels[i].order_ticket;

         if(order_ticket > 0 && OrderSelect(order_ticket))
         {
            if(!m_trade.OrderDelete(order_ticket) ||
               !TradeSucceeded())
            {
               Print("CBoxTrader: Order deletion failed. Ticket=",
                     order_ticket);
            }
         }

         ulong position_id = m_boxes[index].levels[i].position_id;

         if(position_id == 0)
            continue;

         for(int p = PositionsTotal() - 1; p >= 0; p--)
         {
            ulong ticket = PositionGetTicket(p);

            if(ticket == 0)
               continue;

            if((ulong)PositionGetInteger(POSITION_IDENTIFIER) !=
               position_id)
            {
               continue;
            }

            if(PositionGetString(POSITION_SYMBOL) !=
               m_boxes[index].symbol)
            {
               continue;
            }

            if(!m_trade.PositionClose(ticket) || !TradeSucceeded())
               Print("CBoxTrader: Position close failed. Ticket=", ticket);
         }
      }
   }

   //+--------------------------------------------------------------+
   //| History deals                                                |
   //+--------------------------------------------------------------+

   void ApplyDeal(SBoxLevel &level, const SBoxDeal &deal)
   {
      if(deal.position_id == 0)
         return;

      bool is_entry =
         (deal.entry == DEAL_ENTRY_IN ||
          deal.entry == DEAL_ENTRY_INOUT);

      if(level.position_id == 0 &&
         is_entry &&
         level.order_ticket > 0 &&
         level.order_ticket == deal.order_ticket)
      {
         level.position_id = deal.position_id;
      }

      if(level.position_id != deal.position_id)
         return;

      level.realized_profit += deal.profit;

      if(is_entry &&
         (level.execution_time == 0 ||
          deal.deal_time < level.execution_time))
      {
         level.execution_time = deal.deal_time;
      }
   }

   void ApplyDealsToBox(const int index, SBoxDeal &deals[])
   {
      for(int i = 0; i < ArraySize(deals); i++)
         for(int j = 0; j < ArraySize(m_boxes[index].levels); j++)
            ApplyDeal(m_boxes[index].levels[j], deals[i]);
   }

   bool ProcessNewHistoryDeals()
   {
      if(!m_has_pending_box && !m_has_placed_box)
         return true;

      datetime hint = 0;

      if(m_has_pending_box)
         hint = m_boxes[0].created_time;

      if(m_has_placed_box &&
         (hint == 0 || m_boxes[1].created_time < hint))
      {
         hint = m_boxes[1].created_time;
      }

      SBoxDeal deals[];

      if(!m_feed.Collect(hint, deals))
         return false;

      if(m_has_pending_box)
         ApplyDealsToBox(0, deals);

      if(m_has_placed_box)
         ApplyDealsToBox(1, deals);

      return true;
   }

   //+--------------------------------------------------------------+
   //| Profit tracking                                              |
   //+--------------------------------------------------------------+

   //--- Highest and lowest level profit currently held by the box.
   void RefreshProfitRange(const int index)
   {
      m_boxes[index].box_profit_max = 0.0;
      m_boxes[index].box_profit_min = 0.0;

      bool has_level = false;

      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
      {
         if(!BoxLevelIsTradable(m_boxes[index].levels[i]))
            continue;

         double profit = m_boxes[index].levels[i].profit;

         if(!has_level)
         {
            m_boxes[index].box_profit_max = profit;
            m_boxes[index].box_profit_min = profit;
            has_level = true;
            continue;
         }

         m_boxes[index].box_profit_max =
            MathMax(m_boxes[index].box_profit_max, profit);

         m_boxes[index].box_profit_min =
            MathMin(m_boxes[index].box_profit_min, profit);
      }
   }

   void RefreshBox(const int index)
   {
      double   total           = 0.0;
      datetime first_execution = 0;

      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
      {
         if(!BoxLevelIsTradable(m_boxes[index].levels[i]))
            continue;

         double floating = GetFloatingProfit(
            m_boxes[index].levels[i].position_id,
            m_boxes[index].symbol);

         m_boxes[index].levels[i].profit =
            m_boxes[index].levels[i].realized_profit + floating;

         total += m_boxes[index].levels[i].profit;

         datetime executed = m_boxes[index].levels[i].execution_time;

         if(executed > 0 &&
            (first_execution == 0 || executed < first_execution))
         {
            first_execution = executed;
         }
      }

      m_boxes[index].box_profit = total;

      RefreshProfitRange(index);

      if(first_execution > 0 && m_boxes[index].open_time == 0)
      {
         m_boxes[index].open_time = first_execution;
         m_painter.MoveBorder(m_boxes[index], first_execution);
      }
   }

   //+--------------------------------------------------------------+
   //| Closing                                                      |
   //+--------------------------------------------------------------+

   void CloseBox(const int index, const EBoxStatus reason)
   {
      if(index < 0 || index >= m_capacity)
         return;

      if(m_boxes[index].close_time > 0)
         return;

      m_boxes[index].box_status  = reason;
      m_boxes[index].closing_ask = CBoxMarket::Ask(m_boxes[index].symbol);
      m_boxes[index].closing_bid = CBoxMarket::Bid(m_boxes[index].symbol);

      CloseBoxTrades(index);
   }

   bool ResolveExitReason(const int index, EBoxStatus &reason)
   {
      reason = BOX_STATUS_NULL;

      if(m_boxes[index].exit_mode == EXIT_BY_STOP_LOST &&
         m_boxes[index].box_stop_lost > 0.0 &&
         m_boxes[index].box_profit < -m_boxes[index].box_stop_lost)
      {
         reason = BOX_STATUS_CLOSED_BY_STOP_LOST_EXIT;
         return true;
      }

      if(m_boxes[index].exit_mode == EXIT_BY_TARGET_PROFIT &&
         m_boxes[index].box_target_profit > 0.0 &&
         m_boxes[index].box_profit >=
            m_boxes[index].box_target_profit)
      {
         reason = BOX_STATUS_CLOSED_BY_TARGET_PROFIT_EXIT;
         return true;
      }

      if(m_boxes[index].exit_mode != EXIT_BY_BOUNDARY)
         return false;

      double ask = CBoxMarket::Ask(m_boxes[index].symbol);
      double bid = CBoxMarket::Bid(m_boxes[index].symbol);

      for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
      {
         double price = m_boxes[index].levels[i].price;

         if(m_boxes[index].levels[i].type == LEVEL_BOUNDARY_UPPER &&
            price > 0.0 && ask >= price)
         {
            reason = BOX_STATUS_CLOSED_BY_BOUNDARY_EXIT;
            return true;
         }

         if(m_boxes[index].levels[i].type == LEVEL_BOUNDARY_LOWER &&
            price > 0.0 && bid <= price)
         {
            reason = BOX_STATUS_CLOSED_BY_BOUNDARY_EXIT;
            return true;
         }
      }

      return false;
   }

   void MovePlacedBoxToHistory()
   {
      if(!m_has_placed_box)
         return;

      m_boxes[1].close_time = TimeCurrent();

      if(m_boxes[1].box_status == BOX_STATUS_OPENED)
         m_boxes[1].box_status = BOX_STATUS_NULL;

      m_boxes[1].closing_ask = CBoxMarket::Ask(m_boxes[1].symbol);
      m_boxes[1].closing_bid = CBoxMarket::Bid(m_boxes[1].symbol);

      // Drop the oldest history record when the ring is full.
      int last = m_capacity - 1;

      if(last >= 2 && m_boxes[last].created_time > 0)
         m_painter.Delete(m_boxes[last]);

      // Shift history towards the oldest slot.
      for(int i = last; i > 2; i--)
         CopyBoxData(m_boxes[i - 1], m_boxes[i]);

      CopyBoxData(m_boxes[1], m_boxes[2]);

      // Restore the empty placed-box slot.
      InitializeBox(m_boxes[1]);

      m_has_placed_box = false;

      // A pending box, if any, moves into the placed slot.
      if(m_has_pending_box)
      {
         CopyBoxData(m_boxes[0], m_boxes[1]);
         InitializeBox(m_boxes[0]);

         m_has_pending_box = false;
         m_has_placed_box  = true;
      }
   }

   //+--------------------------------------------------------------+
   //| Planting                                                     |
   //+--------------------------------------------------------------+

   bool ValidateNewBox()
   {
      if(m_boxes[0].number_of_positions <= 0 ||
         m_boxes[0].movement_points <= 0 ||
         m_boxes[0].noise_points <= 0 ||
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

      return true;
   }

   bool PlacePlannedTradables(SLevelPlan &plan[])
   {
      for(int i = 0; i < ArraySize(plan); i++)
      {
         if(!BoxLevelTypeIsTradable(plan[i].type))
            continue;

         int level = AddLevel(0, plan[i].price, plan[i].type);

         if(level < 0)
            return false;

         bool is_buy = BoxLevelTypeIsBuy(plan[i].type);

         bool placed = false;

         if(BoxLevelTypeIsMarket(plan[i].type))
         {
            placed = PlaceMarketOrder(0, level, is_buy, plan[i].lot);
         }
         else
         {
            bool is_limit = (plan[i].type == LEVEL_BUY_LIMIT ||
                             plan[i].type == LEVEL_SELL_LIMIT);

            placed = PlacePendingOrder(0, level, is_buy, is_limit,
                                       plan[i].lot);
         }

         if(!placed)
            return false;
      }

      return true;
   }

   bool AppendPlannedBoundaries(SLevelPlan &plan[])
   {
      for(int i = 0; i < ArraySize(plan); i++)
      {
         if(BoxLevelTypeIsTradable(plan[i].type))
            continue;

         if(AddLevel(0, plan[i].price, plan[i].type) < 0)
            return false;
      }

      return true;
   }

   void AbandonPendingBox()
   {
      RollbackOrders(0);

      if(HasActiveTrades(0) || HasMagicPositions())
      {
         m_has_pending_box = true;
         m_painter.Draw(m_boxes[0]);

         Print("CBoxTrader: Partial placement remains active. "
               "Another box cannot be planted.");
      }
      else
      {
         InitializeBox(m_boxes[0]);
      }
   }

   bool PlantBox()
   {
      if(m_has_pending_box || m_has_placed_box)
      {
         Print("CBoxTrader: A box is already pending or open.");
         return false;
      }

      if(!ValidateNewBox())
         return false;

      string symbol = m_boxes[0].symbol;

      if(!SymbolSelect(symbol, true))
      {
         Print("CBoxTrader: Cannot select symbol ", symbol);
         return false;
      }

      MqlTick tick;

      if(!CBoxMarket::ReadTick(symbol, tick))
      {
         Print("CBoxTrader: Invalid market prices.");
         return false;
      }

      SLevelPlan plan[];

      if(!CBoxLayout::Build(m_boxes[0], tick, plan))
      {
         Print("CBoxTrader: Invalid box geometry or spacing.");
         return false;
      }

      if(CBoxLayout::CountTradable(plan) <= 0)
      {
         Print("CBoxTrader: No valid orders could be placed.");
         return false;
      }

      m_boxes[0].created_time = TimeCurrent();
      m_boxes[0].opening_ask  = CBoxMarket::NormalizePrice(symbol, tick.ask);
      m_boxes[0].opening_bid  = CBoxMarket::NormalizePrice(symbol, tick.bid);
      m_boxes[0].open_time    = 0;
      m_boxes[0].close_time   = 0;
      m_boxes[0].box_profit   = 0.0;
      m_boxes[0].box_status   = BOX_STATUS_OPENED;

      m_trade.SetExpertMagicNumber(m_magic_number);
      m_trade.SetDeviationInPoints(20);
      m_trade.SetTypeFillingBySymbol(symbol);

      if(!PlacePlannedTradables(plan))
      {
         AbandonPendingBox();
         return false;
      }

      if(!AppendPlannedBoundaries(plan))
      {
         AbandonPendingBox();
         return false;
      }

      m_has_placed_box = true;

      CopyBoxData(m_boxes[0], m_boxes[1]);
      InitializeBox(m_boxes[0]);

      m_has_pending_box = false;

      m_painter.Draw(m_boxes[1]);

      return true;
   }

   //+--------------------------------------------------------------+
   //| Per-box tick processing                                      |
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

      EBoxStatus reason;

      if(ResolveExitReason(box_index, reason))
         CloseBox(box_index, reason);

      if(m_boxes[box_index].box_status != BOX_STATUS_OPENED &&
         m_boxes[box_index].box_status != BOX_STATUS_NULL)
      {
         CloseBoxTrades(box_index);
      }

      m_painter.UpdateVisual(m_boxes[box_index]);

      if(HasActiveTrades(box_index))
         return;

      if(box_index == 0)
      {
         m_boxes[0].close_time = TimeCurrent();

         if(m_boxes[0].box_status == BOX_STATUS_OPENED)
            m_boxes[0].box_status = BOX_STATUS_NULL;

         CopyBoxData(m_boxes[0], m_boxes[1]);
         InitializeBox(m_boxes[0]);

         m_has_pending_box = false;
         m_has_placed_box  = true;

         box_index = 1;
      }

      if(box_index == 1)
         MovePlacedBoxToHistory();
   }

   //+--------------------------------------------------------------+
   //| History visibility                                           |
   //+--------------------------------------------------------------+

   void UpdateHistoryVisibility()
   {
      for(int i = 2; i < m_capacity; i++)
      {
         if(m_boxes[i].created_time == 0)
            continue;

         if(m_show_history && m_painter.DrawLines())
            m_painter.Draw(m_boxes[i]);
         else
            m_painter.Delete(m_boxes[i]);
      }
   }

public:

   //+--------------------------------------------------------------+
   //| Construction                                                 |
   //+--------------------------------------------------------------+

   CBoxTrader()
   {
      m_magic_number = 0;
      m_comment      = "";

      m_default_symbol   = _Symbol;
      m_default_base_lot = 0.1;

      m_default_opening_filters_names = "";
      m_default_closing_filters_names = "";

      m_default_number_of_positions  = 5;
      m_default_movement_points      = 400;
      m_default_noise_points         = 100;

      m_default_levels_mode       = MODE_0;

      m_default_positions_distance_slope = 1.0;
      m_default_lot_slope                = 1.0;

      m_default_exit_mode = EXIT_BY_BOUNDARY;

      m_default_box_stop_lost     = 0.0;
      m_default_box_target_profit = 0.0;

      m_show_history = true;

      m_history_size = 10;
      m_capacity     = 12;

      m_has_pending_box = false;
      m_has_placed_box  = false;

      ArrayResize(m_boxes, m_capacity);

      for(int i = 0; i < m_capacity; i++)
         InitializeBox(m_boxes[i]);
   }

   ~CBoxTrader()
   {
   }

   //+--------------------------------------------------------------+
   //| Initialization                                               |
   //+--------------------------------------------------------------+

   void OnCreate(const int magic_number,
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
                 int movement_points = 400,
                 int noise_points = 100,
                 EBoxLevelsMode levels_mode = MODE_0,
                 double positions_distance_slope = 1.0,
                 double lot_slope = 1.0,
                 EBoxExitMode exit_mode = EXIT_BY_BOUNDARY,
                 double box_stop_lost = 0.0,
                 double box_target_profit = 0.0)
   {
      m_magic_number = magic_number;

      m_comment = (comment == "")
                  ? IntegerToString(magic_number)
                  : comment;

      m_painter.Configure(m_magic_number,
                          box_levels_length,
                          box_levels_width,
                          box_border_width,
                          box_font_size);

      m_painter.SetDrawLines(draw_lines);

      m_show_history = show_history;

      m_history_size = MathMax(1, history_size);
      m_capacity     = m_history_size + 2;

      ArrayResize(m_boxes, m_capacity);

      for(int i = 0; i < m_capacity; i++)
         InitializeBox(m_boxes[i]);

      m_default_symbol   = (symbol == "") ? _Symbol : symbol;
      m_default_base_lot = base_lot;

      m_default_opening_filters_names = opening_filters_names;
      m_default_closing_filters_names = closing_filters_names;

      m_default_number_of_positions = number_of_positions;
      m_default_movement_points     = movement_points;
      m_default_noise_points        = noise_points;

      m_default_levels_mode         = levels_mode;

      m_default_positions_distance_slope = positions_distance_slope;
      m_default_lot_slope                = lot_slope;

      m_default_exit_mode = exit_mode;

      m_default_box_stop_lost     = box_stop_lost;
      m_default_box_target_profit = box_target_profit;

      m_trade.SetExpertMagicNumber(m_magic_number);
      m_trade.SetDeviationInPoints(20);
      m_trade.LogLevel(LOG_LEVEL_ERRORS);

      m_feed.Reset();

      m_has_pending_box = false;
      m_has_placed_box  = false;
   }

   //+--------------------------------------------------------------+
   //| Tick                                                         |
   //+--------------------------------------------------------------+

   void OnTick()
   {
      if(!m_has_pending_box && !m_has_placed_box)
         return;

      if(!ProcessNewHistoryDeals())
         return;

      if(m_has_pending_box)
         ProcessBox(0);

      if(m_has_placed_box)
         ProcessBox(1);
   }

   //+--------------------------------------------------------------+
   //| Plant positions                                              |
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
   //| Box data access                                              |
   //+--------------------------------------------------------------+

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
         if(m_boxes[i].created_time > 0)
            count++;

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

      return (count > 0);
   }

   //+--------------------------------------------------------------+
   //| Drawing settings                                             |
   //+--------------------------------------------------------------+

   void SetBoxLevelsLength(const int value)
   {
      m_painter.SetLevelsLength(value);
      UpdateHistoryVisibility();
   }

   int GetBoxLevelsLength()
   {
      return m_painter.GetLevelsLength();
   }

   void SetBoxLevelsWidth(const int value)
   {
      m_painter.SetLevelsWidth(value);
      UpdateHistoryVisibility();
   }

   int GetBoxLevelsWidth()
   {
      return m_painter.GetLevelsWidth();
   }

   void SetBoxBorderWidth(const int value)
   {
      m_painter.SetBorderWidth(value);
      UpdateHistoryVisibility();
   }

   int GetBoxBorderWidth()
   {
      return m_painter.GetBorderWidth();
   }

   void SetBoxFontSize(const int value)
   {
      m_painter.SetFontSize(value);
      UpdateHistoryVisibility();
   }

   int GetBoxFontSize()
   {
      return m_painter.GetFontSize();
   }

   void SetDrawLines(const bool value)
   {
      m_painter.SetDrawLines(value);

      if(!value)
      {
         for(int i = 0; i < m_capacity; i++)
            if(m_boxes[i].created_time > 0)
               m_painter.Delete(m_boxes[i]);
      }
      else
      {
         if(m_has_pending_box)
            m_painter.Draw(m_boxes[0]);

         if(m_has_placed_box)
            m_painter.Draw(m_boxes[1]);

         UpdateHistoryVisibility();
      }
   }

   bool GetDrawLines()
   {
      return m_painter.DrawLines();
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
   //| Pending box settings                                         |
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

   void SetMovementPoints(const int value)
   {
      if(value > 0)
         m_default_movement_points = value;
   }

   int GetMovementPoints()
   {
      return m_default_movement_points;
   }

   void SetNoisePoints(const int value)
   {
      if(value > 0)
         m_default_noise_points = value;
   }

   int GetNoisePoints()
   {
      return m_default_noise_points;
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
   //| Exit settings                                                |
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
   //| Active box controls                                          |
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
            Print("CBoxTrader: Failed to close position ", ticket);
      }

      for(int i = OrdersTotal() - 1; i >= 0; i--)
      {
         ulong ticket = OrderGetTicket(i);

         if(ticket == 0)
            continue;

         if(OrderGetInteger(ORDER_MAGIC) != m_magic_number)
            continue;

         if(!m_trade.OrderDelete(ticket) || !TradeSucceeded())
            Print("CBoxTrader: Failed to delete order ", ticket);
      }
   }

   bool SetClosingFiltersValuesForPlacedBox(const string value)
   {
      if(!m_has_placed_box)
         return false;

      m_boxes[1].closing_filters_values = value;
      return true;
   }

   //+--------------------------------------------------------------+
   //| CSV export                                                   |
   //+--------------------------------------------------------------+

   string JoinLevelPrices(const int index)
   {
      if(index < 0 || index >= m_capacity)
         return "";

      return CBoxCsv::JoinPrices(m_boxes[index]);
   }

   string JoinLevelProfits(const int index)
   {
      if(index < 0 || index >= m_capacity)
         return "";

      return CBoxCsv::JoinProfits(m_boxes[index]);
   }

   string JoinLevelTypes(const int index)
   {
      if(index < 0 || index >= m_capacity)
         return "";

      return CBoxCsv::JoinTypes(m_boxes[index]);
   }

   string StatusToString(const EBoxStatus status)
   {
      return CBoxCsv::StatusName(status);
   }

   bool SaveToCsv()
   {
      return CBoxCsv::Save(m_boxes,
                           m_capacity,
                           m_magic_number,
                           m_default_symbol);
   }
};

#endif // CBOXTRADER_MQH
//+--------