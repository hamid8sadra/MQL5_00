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
//--- Version of the box table mirrored to the state file. Bump it whenever
//--- SBoxData / SBoxLevel change so an outdated file is ignored.
#define CBOXTRADER_STATE_VERSION 1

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

   //--- Last time the box table was mirrored to the state file
   datetime m_last_state_save;

   //--- Tester awareness. The Strategy Tester keeps symbol and timeframe
   //--- fixed and re-runs OnInit() for every pass, so the on-disk box table
   //--- and the per-tick chart redraws are pure overhead there. Outside the
   //--- tester m_tester_mode stays false, so live/demo behaviour is unchanged.
   bool     m_tester_mode;    // running inside the Strategy Tester
   bool     m_tester_draw;    // chart objects are wanted inside the tester
   bool     m_draw_requested; // drawing as requested by the caller

   //--- Last bar and last status the visuals were refreshed for (tester throttle)
   datetime   m_visual_bar;
   EBoxStatus m_visual_status;

   //--- Drawing runs when the caller asked for it and, inside the tester,
   //--- only when drawing in the tester was explicitly left enabled.
   bool DrawingEnabled()
   {
      return m_draw_requested && (!m_tester_mode || m_tester_draw);
   }

   void ApplyDrawState()
   {
      m_painter.SetDrawLines(DrawingEnabled());
   }

   //+--------------------------------------------------------------+
   //| Box data helpers                                             |
   //+--------------------------------------------------------------+

   //--- Refreshes the box visuals. Inside the tester the per-tick chart object
   //--- churn is the dominant cost, so the refresh is throttled to one per bar
   //--- and to every status change. The drawing itself is unchanged.
   void UpdateBoxVisual(const int index)
   {
      if(!DrawingEnabled())
         return;

      if(m_tester_mode)
      {
         datetime bar = iTime(m_boxes[index].symbol, PERIOD_CURRENT, 0);

         //--- bar <= 0 means the symbol has no history yet: do not throttle.
         if(bar > 0 && bar == m_visual_bar &&
            m_boxes[index].box_status == m_visual_status)
         {
            return;
         }

         m_visual_bar    = bar;
         m_visual_status = m_boxes[index].box_status;
      }

      m_painter.UpdateVisual(m_boxes[index]);
   }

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

   //+--------------------------------------------------------------+
   //| State persistence                                            |
   //|                                                              |
   //| A timeframe, symbol or template change reinitialises the EA  |
   //| and with it this object, while the box orders and positions  |
   //| keep running. The box table is therefore mirrored to         |
   //| MQL5/Files and reloaded from OnCreate(), so the program never |
   //| loses track of a box it has already planted.                 |
   //+--------------------------------------------------------------+

   string StateFileName()
   {
      string symbol = (m_default_symbol == "") ? _Symbol : m_default_symbol;

      return StringFormat("CBoxTrader_State_%d_%s.bin",
                          m_magic_number,
                          symbol);
   }

   bool HasHistoryBoxes()
   {
      for(int i = 2; i < m_capacity; i++)
         if(m_boxes[i].created_time > 0)
            return true;

      return false;
   }

   //--- Any live order or position owned by this program on the box symbol.
   bool HasMagicTrading()
   {
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);

         if(ticket == 0)
            continue;

         if(PositionGetInteger(POSITION_MAGIC) == m_magic_number &&
            PositionGetString(POSITION_SYMBOL) == m_default_symbol)
         {
            return true;
         }
      }

      for(int i = OrdersTotal() - 1; i >= 0; i--)
      {
         ulong ticket = OrderGetTicket(i);

         if(ticket == 0)
            continue;

         if(OrderGetInteger(ORDER_MAGIC) == m_magic_number &&
            OrderGetString(ORDER_SYMBOL) == m_default_symbol)
         {
            return true;
         }
      }

      return false;
   }

   //--- Length-prefixed string write: binary files have no delimiters.
   void WriteFileString(const int handle, const string value)
   {
      int length = StringLen(value);

      FileWriteInteger(handle, length);

      if(length > 0)
         FileWriteString(handle, value, length);
   }

   string ReadFileString(const int handle)
   {
      int length = (int)FileReadInteger(handle);

      if(length <= 0 || length > 4096)
         return "";

      return FileReadString(handle, length);
   }

   void WriteBoxToFile(const int handle, const SBoxData &box)
   {
      FileWriteLong(handle, (long)box.created_time);
      FileWriteLong(handle, (long)box.open_time);
      FileWriteLong(handle, (long)box.close_time);

      WriteFileString(handle, box.symbol);

      FileWriteDouble(handle, box.base_lot);

      WriteFileString(handle, box.opening_filters_names);
      WriteFileString(handle, box.opening_filters_values);
      WriteFileString(handle, box.closing_filters_names);
      WriteFileString(handle, box.closing_filters_values);

      FileWriteDouble(handle, box.opening_ask);
      FileWriteDouble(handle, box.opening_bid);
      FileWriteDouble(handle, box.closing_ask);
      FileWriteDouble(handle, box.closing_bid);

      FileWriteInteger(handle, box.number_of_positions);
      FileWriteInteger(handle, box.noise_points);
      FileWriteInteger(handle, box.movement_points);

      FileWriteInteger(handle, (int)box.levels_mode);

      FileWriteDouble(handle, box.positions_distance_slope);
      FileWriteDouble(handle, box.lot_slope);

      FileWriteInteger(handle, (int)box.exit_mode);

      FileWriteDouble(handle, box.box_profit);
      FileWriteDouble(handle, box.box_profit_max);
      FileWriteDouble(handle, box.box_profit_min);
      FileWriteDouble(handle, box.box_stop_lost);
      FileWriteDouble(handle, box.box_target_profit);

      FileWriteInteger(handle, (int)box.box_status);

      int count = ArraySize(box.levels);

      FileWriteInteger(handle, count);

      for(int i = 0; i < count; i++)
      {
         FileWriteDouble(handle, box.levels[i].price);
         FileWriteLong(handle, (long)box.levels[i].order_ticket);
         FileWriteLong(handle, (long)box.levels[i].position_id);
         FileWriteDouble(handle, box.levels[i].profit);
         FileWriteInteger(handle, (int)box.levels[i].type);
         FileWriteDouble(handle, box.levels[i].realized_profit);
         FileWriteLong(handle, (long)box.levels[i].execution_time);
      }
   }

   bool ReadBoxFromFile(const int handle, SBoxData &box)
   {
      box.created_time = (datetime)FileReadLong(handle);
      box.open_time    = (datetime)FileReadLong(handle);
      box.close_time   = (datetime)FileReadLong(handle);

      box.symbol = ReadFileString(handle);

      box.base_lot = FileReadDouble(handle);

      box.opening_filters_names  = ReadFileString(handle);
      box.opening_filters_values = ReadFileString(handle);
      box.closing_filters_names  = ReadFileString(handle);
      box.closing_filters_values = ReadFileString(handle);

      box.opening_ask = FileReadDouble(handle);
      box.opening_bid = FileReadDouble(handle);
      box.closing_ask = FileReadDouble(handle);
      box.closing_bid = FileReadDouble(handle);

      box.number_of_positions = (int)FileReadInteger(handle);
      box.noise_points        = (int)FileReadInteger(handle);
      box.movement_points     = (int)FileReadInteger(handle);

      box.levels_mode = (EBoxLevelsMode)FileReadInteger(handle);

      box.positions_distance_slope = FileReadDouble(handle);
      box.lot_slope                = FileReadDouble(handle);

      box.exit_mode = (EBoxExitMode)FileReadInteger(handle);

      box.box_profit        = FileReadDouble(handle);
      box.box_profit_max    = FileReadDouble(handle);
      box.box_profit_min    = FileReadDouble(handle);
      box.box_stop_lost     = FileReadDouble(handle);
      box.box_target_profit = FileReadDouble(handle);

      box.box_status = (EBoxStatus)FileReadInteger(handle);

      int count = (int)FileReadInteger(handle);

      if(count < 0 || count > 256)
         return false;

      ArrayResize(box.levels, 0);

      for(int i = 0; i < count; i++)
      {
         if(ArrayResize(box.levels, i + 1) != i + 1)
            return false;

         box.levels[i].price = FileReadDouble(handle);
         box.levels[i].order_ticket = (ulong)FileReadLong(handle);
         box.levels[i].position_id  = (ulong)FileReadLong(handle);
         box.levels[i].profit       = FileReadDouble(handle);
         box.levels[i].type = (EBoxLevelType)FileReadInteger(handle);
         box.levels[i].position_type = BoxLevelTypeName(box.levels[i].type);
         box.levels[i].realized_profit = FileReadDouble(handle);
         box.levels[i].execution_time  = (datetime)FileReadLong(handle);
      }

      return true;
   }

   void DeleteStateFile()
   {
      string filename = StateFileName();

      if(FileIsExist(filename))
         FileDelete(filename);
   }

   //--- Drops the in-memory table and the mirrored file.
   void ClearState()
   {
      for(int i = 0; i < m_capacity; i++)
         InitializeBox(m_boxes[i]);

      m_has_pending_box = false;
      m_has_placed_box  = false;

      DeleteStateFile();
   }

   void SaveState()
   {
      if(!m_has_pending_box && !m_has_placed_box && !HasHistoryBoxes())
      {
         DeleteStateFile();
         return;
      }

      string filename = StateFileName();

      int handle = FileOpen(filename, FILE_WRITE | FILE_BIN);

      if(handle == INVALID_HANDLE)
      {
         Print("CBoxTrader: Cannot write state file ", filename,
               ". Error=", GetLastError());
         return;
      }

      int flags = 0;

      if(m_has_pending_box)
         flags |= 1;

      if(m_has_placed_box)
         flags |= 2;

      FileWriteInteger(handle, CBOXTRADER_STATE_VERSION);
      FileWriteInteger(handle, m_magic_number);
      FileWriteInteger(handle, m_capacity);
      FileWriteInteger(handle, flags);

      for(int i = 0; i < m_capacity; i++)
         WriteBoxToFile(handle, m_boxes[i]);

      FileClose(handle);
   }

   void RestoreBoxVisuals()
   {
      if(!m_painter.DrawLines())
         return;

      if(m_has_pending_box)
         m_painter.Draw(m_boxes[0]);

      if(m_has_placed_box)
         m_painter.Draw(m_boxes[1]);

      for(int i = 2; i < m_capacity; i++)
      {
         if(m_boxes[i].created_time == 0)
            continue;

         if(m_show_history)
            m_painter.Draw(m_boxes[i]);
         else
            m_painter.Delete(m_boxes[i]);
      }
   }

   //--- Reloads the box table written by SaveState(). Returns false when
   //--- there is nothing (valid) to restore.
   bool LoadState()
   {
      string filename = StateFileName();

      if(!FileIsExist(filename))
         return false;

      int handle = FileOpen(filename, FILE_READ | FILE_BIN);

      if(handle == INVALID_HANDLE)
         return false;

      int version  = (int)FileReadInteger(handle);
      int magic    = (int)FileReadInteger(handle);
      int capacity = (int)FileReadInteger(handle);
      int flags    = (int)FileReadInteger(handle);

      if(version != CBOXTRADER_STATE_VERSION ||
         magic != m_magic_number ||
         capacity != m_capacity)
      {
         FileClose(handle);
         DeleteStateFile();
         return false;
      }

      bool ok = true;

      for(int i = 0; i < m_capacity && ok; i++)
      {
         SBoxData box;
         InitializeBox(box);

         if(!ReadBoxFromFile(handle, box))
         {
            ok = false;
            break;
         }

         if(box.created_time == 0 || box.symbol != m_default_symbol)
         {
            InitializeBox(m_boxes[i]);
            continue;
         }

         if(!CopyBoxData(box, m_boxes[i]))
            ok = false;
      }

      FileClose(handle);

      if(!ok)
      {
         ClearState();
         return false;
      }

      m_has_pending_box = ((flags & 1) != 0 && m_boxes[0].created_time > 0);
      m_has_placed_box  = ((flags & 2) != 0 && m_boxes[1].created_time > 0);

      //--- Nothing is running any more: the file is stale (terminal
      //--- restarted, trades closed manually outside the program).
      if(!m_has_pending_box && !m_has_placed_box)
      {
         ClearState();
         return false;
      }

      //--- The deal feed replays the history from the box creation time
      //--- after a restart, so the realized part must start at zero or
      //--- every deal would be counted twice.
      for(int index = 0; index < 2; index++)
      {
         if((index == 0 && !m_has_pending_box) ||
            (index == 1 && !m_has_placed_box))
         {
            continue;
         }

         for(int i = 0; i < ArraySize(m_boxes[index].levels); i++)
            m_boxes[index].levels[i].realized_profit = 0.0;
      }

      RestoreBoxVisuals();

      Print("CBoxTrader: Box state restored from ", filename);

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
      {
         Print("CBoxTrader: OrderSend failed. Retcode=",
               m_trade.ResultRetcode(), " [",
               m_trade.ResultRetcodeDescription(), "] Comment=",
               m_trade.ResultComment());
         return false;
      }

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
      {
         Print("CBoxTrader: OrderSend failed. Retcode=",
               m_trade.ResultRetcode(), " [",
               m_trade.ResultRetcodeDescription(), "] Comment=",
               m_trade.ResultComment());
         return false;
      }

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

   //--- Running extremes of the box net profit. box_profit moves with the
   //--- market until the box closes, so every refresh keeps the highest and
   //--- the lowest value it has reached since the box was planted (seeded
   //--- with 0.0, the profit at planting time).
   void TrackProfitRange(const int index)
   {
      double profit = m_boxes[index].box_profit;

      if(profit > m_boxes[index].box_profit_max)
         m_boxes[index].box_profit_max = profit;

      if(profit < m_boxes[index].box_profit_min)
         m_boxes[index].box_profit_min = profit;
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

      TrackProfitRange(index);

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
      if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
      {
         Print("CBoxTrader: Algo Trading is disabled in the terminal. "
               "Turn on the 'Algo Trading' button (Ctrl+E) and retry.");
         return false;
      }

      if(!MQLInfoInteger(MQL_TRADE_ALLOWED))
      {
         Print("CBoxTrader: Algo Trading is not allowed for this Expert. "
               "Enable 'Allow Algo Trading' in the EA properties.");
         return false;
      }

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
      m_boxes[0].box_profit     = 0.0;
      m_boxes[0].box_profit_max = 0.0;
      m_boxes[0].box_profit_min = 0.0;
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

      UpdateBoxVisual(box_index);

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

      m_tester_mode    = false;
      m_tester_draw    = false;
      m_draw_requested = true;
      m_visual_bar     = 0;
      m_visual_status  = BOX_STATUS_NULL;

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

      m_draw_requested = draw_lines;

      //--- Tester detection is automatic; SetTesterMode() and SetTesterDraw()
      //--- let the EA override it after OnCreate().
      m_tester_mode = (MQLInfoInteger(MQL_TESTER) != 0);
      m_tester_draw = (MQLInfoInteger(MQL_VISUAL_MODE) != 0);

      ApplyDrawState();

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

      FlushState();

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
      m_draw_requested = value;
      ApplyDrawState();

      if(!DrawingEnabled())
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
      return m_draw_requested;
   }

   //+--------------------------------------------------------------+
   //| Tester mode                                                  |
   //+--------------------------------------------------------------+

   //--- The Strategy Tester is detected automatically inside OnCreate().
   //--- These setters let an EA override that detection.
   void SetTesterMode(const bool value)
   {
      m_tester_mode = value;
      m_visual_bar  = 0;

      ApplyDrawState();
   }

   bool IsTesterMode()
   {
      return m_tester_mode;
   }

   //--- Chart objects inside the tester. Defaults to the visual-mode flag;
   //--- disabling them is the single biggest backtest speed-up.
   void SetTesterDraw(const bool value)
   {
      m_tester_draw = value;
      m_visual_bar  = 0;

      ApplyDrawState();
   }

   bool GetTesterDraw()
   {
      return m_tester_draw;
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

   //+--------------------------------------------------------------+
   //| Persisted state                                              |
   //+--------------------------------------------------------------+

   //--- Mirrors the box table to MQL5/Files. Called from OnTick() (throttled)
   //--- and from OnDeinit() with force=true, so a timeframe / symbol /
   //--- template change does not lose an open box.
   void FlushState(const bool force = false)
   {
      //--- The tester keeps symbol and timeframe fixed and re-runs OnInit()
      //--- for every pass, so the state file costs disk time and would leak
      //--- one pass into the next one.
      if(m_tester_mode)
         return;

      if(!force && !m_has_pending_box && !m_has_placed_box &&
         !HasHistoryBoxes())
      {
         return;
      }

      datetime now = TimeCurrent();

      if(!force && m_last_state_save > 0 && now - m_last_state_save < 2)
         return;

      m_last_state_save = now;

      SaveState();
   }

   //--- Re-establishes the box table (and its chart objects) after the
   //--- program has been reinitialised. Call it once, after OnCreate().
   bool RestoreState()
   {
      //--- Nothing to restore in the tester: every pass starts with an empty
      //--- box table, and reading a previous run would corrupt it.
      if(m_tester_mode)
         return false;

      return LoadState();
   }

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