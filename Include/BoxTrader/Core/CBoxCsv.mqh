//+------------------------------------------------------------------+
//| CBoxCsv.mqh                                                      |
//| CSV export of closed box history                                 |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_CSV_MQH
#define CBOXTRADER_CSV_MQH

#property strict

#include "BoxTypes.mqh"
#include "CBoxMarket.mqh"

class CBoxCsv
{
public:

   static string StatusName(const EBoxStatus status)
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

   static string JoinPrices(const SBoxData &box)
   {
      string result = "";
      int digits = CBoxMarket::Digits(box.symbol);

      for(int i = 0; i < ArraySize(box.levels); i++)
      {
         if(i > 0)
            result += ",";

         result += DoubleToString(box.levels[i].price, digits);
      }

      return result;
   }

   static string JoinProfits(const SBoxData &box)
   {
      string result = "";

      for(int i = 0; i < ArraySize(box.levels); i++)
      {
         if(i > 0)
            result += ",";

         result += DoubleToString(box.levels[i].profit, 2);
      }

      return result;
   }

   static string JoinTypes(const SBoxData &box)
   {
      string result = "";

      for(int i = 0; i < ArraySize(box.levels); i++)
      {
         if(i > 0)
            result += ",";

         result += box.levels[i].position_type;
      }

      return result;
   }

   //--- Writes the closed boxes found in the history slots.
   static bool Save(SBoxData &boxes[],
                    const int capacity,
                    const int magic_number,
                    const string symbol_hint)
   {
      int count = 0;

      for(int i = 2; i < capacity; i++)
         if(boxes[i].created_time > 0)
            count++;

      if(count == 0)
      {
         Print("CBoxTrader: No closed box history to export.");
         return false;
      }

      string filename = StringFormat("BoxData_%d_%s.csv",
                                     magic_number,
                                     symbol_hint);

      int handle = FileOpen(filename,
                            FILE_WRITE | FILE_CSV | FILE_ANSI,
                            ',');

      if(handle == INVALID_HANDLE)
      {
         Print("CBoxTrader: FileOpen failed. Error=", GetLastError());
         return false;
      }

      FileWrite(handle,
                "created_time", "open_time", "close_time", "symbol",
                "box_profit", "box_profit_max", "box_profit_min",
                "opening_ask", "opening_bid",
                "closing_ask", "closing_bid", "base_lot",
                "opening_filters_names", "opening_filters_values",
                "closing_filters_names", "closing_filters_values",
                "number_of_positions", "noise_points", "movement_points",
                "levels_mode",
                "positions_distance_slope", "lot_slope",
                "exit_mode", "box_stop_lost", "box_target_profit",
                "box_status", "level_prices", "level_types",
                "level_profits");

      for(int i = 2; i < capacity; i++)
      {
         if(boxes[i].created_time == 0)
            continue;

         int digits = CBoxMarket::Digits(boxes[i].symbol);

         FileWrite(handle,
                   TimeToString(boxes[i].created_time,
                                TIME_DATE | TIME_SECONDS),
                   boxes[i].open_time == 0 ? "" :
                   TimeToString(boxes[i].open_time,
                                TIME_DATE | TIME_SECONDS),
                   boxes[i].close_time == 0 ? "" :
                   TimeToString(boxes[i].close_time,
                                TIME_DATE | TIME_SECONDS),
                   boxes[i].symbol,
                   DoubleToString(boxes[i].box_profit, 2),
                   DoubleToString(boxes[i].box_profit_max, 2),
                   DoubleToString(boxes[i].box_profit_min, 2),
                   DoubleToString(boxes[i].opening_ask, digits),
                   DoubleToString(boxes[i].opening_bid, digits),
                   DoubleToString(boxes[i].closing_ask, digits),
                   DoubleToString(boxes[i].closing_bid, digits),
                   DoubleToString(boxes[i].base_lot, 4),
                   boxes[i].opening_filters_names,
                   boxes[i].opening_filters_values,
                   boxes[i].closing_filters_names,
                   boxes[i].closing_filters_values,
                   boxes[i].number_of_positions,
                   boxes[i].noise_points,
                   boxes[i].movement_points,
                   (int)boxes[i].levels_mode,
                   DoubleToString(boxes[i].positions_distance_slope, 8),
                   DoubleToString(boxes[i].lot_slope, 8),
                   (int)boxes[i].exit_mode,
                   DoubleToString(boxes[i].box_stop_lost, 2),
                   DoubleToString(boxes[i].box_target_profit, 2),
                   StatusName(boxes[i].box_status),
                   JoinPrices(boxes[i]),
                   JoinTypes(boxes[i]),
                   JoinProfits(boxes[i]));
      }

      FileClose(handle);

      Print("CBoxTrader: Saved ", filename);

      return true;
   }
};

#endif // CBOXTRADER_CSV_MQH
//+------------------------------------------------------------------+
