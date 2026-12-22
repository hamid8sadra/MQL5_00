//+------------------------------------------------------------------+
//| CBoxLayout.mqh                                                   |
//| Pure box level planning: spacing math, prices, lots, boundaries  |
//| No trading, no drawing, no chart state                           |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_LAYOUT_MQH
#define CBOXTRADER_LAYOUT_MQH

#property strict

#include "BoxTypes.mqh"
#include "CBoxMarket.mqh"

//--- One planned level of a new box
struct SLevelPlan
{
   double        price;
   EBoxLevelType type;
   double        lot;
};

class CBoxLayout
{
public:

   //--- Base distance of the geometric spacing progression.
   static double GeometricBase(const double height,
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

         if(!MathIsValidNumber(sum) || !MathIsValidNumber(term))
            return 0.0;
      }

      if(sum <= 0.0)
         return 0.0;

      return height / sum;
   }

   //--- Builds the level plan for the box levels mode. Tradable levels come
   //--- first in placement order, then the boundaries and PRICE_ZERO.
   //--- Returns false when the box geometry cannot produce valid levels.
   static bool Build(const SBoxData &box,
                     const MqlTick &tick,
                     SLevelPlan &plan[])
   {
      ArrayResize(plan, 0);

      switch(box.levels_mode)
      {
         case MODE_1:
            return BuildOneSided(box, tick, true, plan);

         case MODE_2:
            return BuildOneSided(box, tick, false, plan);

         case MODE_0:
         default:
            return BuildTwoSided(box, tick, plan);
      }
   }

   static int CountTradable(SLevelPlan &plan[])
   {
      int count = 0;

      for(int i = 0; i < ArraySize(plan); i++)
         if(BoxLevelTypeIsTradable(plan[i].type))
            count++;

      return count;
   }

private:

   //--- MODE_0: SELL_STOP ladder below and BUY_STOP ladder above PRICE_ZERO.
   static bool BuildTwoSided(const SBoxData &box,
                             const MqlTick &tick,
                             SLevelPlan &plan[])
   {
      ArrayResize(plan, 0);

      string symbol = box.symbol;
      double point  = CBoxMarket::Point(symbol);

      if(point <= 0.0)
         return false;

      double tick_size    = CBoxMarket::TickSize(symbol);
      double min_distance = CBoxMarket::StopsDistance(symbol);

      //--- Boundary is permanently included: it acts as one extra
      //--- virtual level after the last order level.
      int tradable_count = box.number_of_positions + 1;

      // The boundary acts as one extra virtual level after the last order
      // level, so the progression must be spread over tradable_count gaps:
      // the gaps between order levels plus the final gap to the boundary.
      double initial_distance = GeometricBase(
         box.movement_points * point,
         tradable_count,
         box.positions_distance_slope
      );

      if(initial_distance < tick_size - point * 0.1)
         return false;

      double buy_price  = tick.ask + box.noise_points * point;
      double sell_price = tick.bid - box.noise_points * point;

      for(int i = 0; i < tradable_count; i++)
      {
         if(i > 0)
         {
            double distance = initial_distance *
               MathPow(box.positions_distance_slope, i - 1);

            if(!MathIsValidNumber(distance) || distance <= 0.0)
            {
               ArrayResize(plan, 0);
               return false;
            }

            buy_price  += distance;
            sell_price -= distance;

            buy_price  = CBoxMarket::NormalizePrice(symbol, buy_price);
            sell_price = CBoxMarket::NormalizePrice(symbol, sell_price);
         }

         double raw_lot = box.base_lot * MathPow(box.lot_slope, i);

         if(!MathIsValidNumber(raw_lot) || raw_lot <= 0.0)
            continue;

         double lot = CBoxMarket::NormalizeLot(symbol, raw_lot);

         if(lot <= 0.0)
            continue;

         if(buy_price >= tick.ask + min_distance - point * 0.1)
         {
            if(!Append(plan, buy_price, LEVEL_BUY_STOP, lot))
               return false;
         }

         if(sell_price <= tick.bid - min_distance + point * 0.1)
         {
            if(!Append(plan, sell_price, LEVEL_SELL_STOP, lot))
               return false;
         }
      }

      // Boundary is always the next virtual level in the same progression.
      double extra_distance = initial_distance *
         MathPow(box.positions_distance_slope, tradable_count - 1);

      double boundary_upper = CBoxMarket::NormalizePrice(
         symbol, buy_price + extra_distance);

      double boundary_lower = CBoxMarket::NormalizePrice(
         symbol, sell_price - extra_distance);

      if(!Append(plan, boundary_upper, LEVEL_BOUNDARY_UPPER, 0.0))
         return false;

      if(!Append(plan, boundary_lower, LEVEL_BOUNDARY_LOWER, 0.0))
         return false;

      // Box zero reference: the mid price the box was planted around.
      double zero_price = CBoxMarket::NormalizePrice(
         symbol, (tick.ask + tick.bid) * 0.5);

      if(!Append(plan, zero_price, LEVEL_PRICE_ZERO, 0.0))
         return false;

      return true;
   }

   //--- MODE_1: one-sided BUY ladder, first level at PRICE_ZERO - noise,
   //--- last level at PRICE_ZERO + movement. MODE_2 is the SELL mirror.
   //--- Levels on the far side of the market become limit orders, levels
   //--- too close to the market become market entries.
   static bool BuildOneSided(const SBoxData &box,
                             const MqlTick &tick,
                             const bool buy_side,
                             SLevelPlan &plan[])
   {
      ArrayResize(plan, 0);

      string symbol = box.symbol;
      double point  = CBoxMarket::Point(symbol);

      if(point <= 0.0)
         return false;

      double tick_size    = CBoxMarket::TickSize(symbol);
      double min_distance = CBoxMarket::StopsDistance(symbol);

      //--- Same level count convention as MODE_0.
      int level_count = box.number_of_positions + 1;
      int gaps        = level_count - 1;

      if(gaps <= 0)
         return false;

      // Box zero reference: the mid price the box is planted around.
      double zero_price = CBoxMarket::NormalizePrice(
         symbol, (tick.ask + tick.bid) * 0.5);

      double noise_distance    = box.noise_points * point;
      double movement_distance = box.movement_points * point;

      //--- The ladder spans noise_points + movement_points from its first
      //--- order level to its last order level.
      double height = noise_distance + movement_distance;

      double initial_distance = GeometricBase(
         height,
         gaps,
         box.positions_distance_slope
      );

      if(initial_distance < tick_size - point * 0.1)
         return false;

      double price = CBoxMarket::NormalizePrice(
         symbol,
         buy_side ? zero_price - noise_distance : zero_price + noise_distance);

      for(int i = 0; i < level_count; i++)
      {
         if(i > 0)
         {
            double distance = initial_distance *
               MathPow(box.positions_distance_slope, i - 1);

            if(!MathIsValidNumber(distance) || distance <= 0.0)
            {
               ArrayResize(plan, 0);
               return false;
            }

            price += buy_side ? distance : -distance;
            price  = CBoxMarket::NormalizePrice(symbol, price);
         }

         double raw_lot = box.base_lot * MathPow(box.lot_slope, i);

         if(!MathIsValidNumber(raw_lot) || raw_lot <= 0.0)
            continue;

         double lot = CBoxMarket::NormalizeLot(symbol, raw_lot);

         if(lot <= 0.0)
            continue;

         EBoxLevelType type;

         if(!ResolveOrderType(buy_side, price, tick, min_distance, point, type))
            continue;

         if(!Append(plan, price, type, lot))
            return false;
      }

      //--- Progression boundary: the next term of the same progression,
      //--- mirroring the MODE_0 boundary on the ladder's far side.
      double extra_distance = initial_distance *
         MathPow(box.positions_distance_slope, gaps);

      double boundary_progression = CBoxMarket::NormalizePrice(
         symbol, buy_side ? price + extra_distance : price - extra_distance);

      //--- Static boundary on the empty side: PRICE_ZERO -/+ 2 * noise.
      double boundary_opposite = CBoxMarket::NormalizePrice(
         symbol,
         buy_side ? zero_price - 2.0 * noise_distance
                  : zero_price + 2.0 * noise_distance);

      if(buy_side)
      {
         if(!Append(plan, boundary_progression, LEVEL_BOUNDARY_UPPER, 0.0))
            return false;

         if(!Append(plan, boundary_opposite, LEVEL_BOUNDARY_LOWER, 0.0))
            return false;
      }
      else
      {
         if(!Append(plan, boundary_opposite, LEVEL_BOUNDARY_UPPER, 0.0))
            return false;

         if(!Append(plan, boundary_progression, LEVEL_BOUNDARY_LOWER, 0.0))
            return false;
      }

      if(!Append(plan, zero_price, LEVEL_PRICE_ZERO, 0.0))
         return false;

      return true;
   }

   //--- Chooses the order role for a one-sided level.
   //--- A buy level above the ask is a stop entry, below the bid a limit
   //--- entry, and inside the market/noise band a market entry.
   //--- Sell levels are the exact mirror.
   static bool ResolveOrderType(const bool buy_side,
                                const double price,
                                const MqlTick &tick,
                                const double min_distance,
                                const double point,
                                EBoxLevelType &type)
   {
      type = LEVEL_NULL;

      double stop_above = tick.ask + min_distance - point * 0.1;
      double stop_below = tick.bid - min_distance + point * 0.1;

      if(buy_side)
      {
         if(price >= stop_above)
         {
            type = LEVEL_BUY_STOP;
            return true;
         }

         if(price <= stop_below)
         {
            type = LEVEL_BUY_LIMIT;
            return true;
         }

         type = LEVEL_BUY_MARKET;
         return true;
      }

      if(price <= stop_below)
      {
         type = LEVEL_SELL_STOP;
         return true;
      }

      if(price >= stop_above)
      {
         type = LEVEL_SELL_LIMIT;
         return true;
      }

      type = LEVEL_SELL_MARKET;
      return true;
   }

   static bool Append(SLevelPlan &plan[],
                      const double price,
                      const EBoxLevelType type,
                      const double lot)
   {
      int count = ArraySize(plan);

      if(ArrayResize(plan, count + 1) != count + 1)
         return false;

      plan[count].price = price;
      plan[count].type  = type;
      plan[count].lot   = lot;

      return true;
   }
};

#endif // CBOXTRADER_LAYOUT_MQH
//+------------------------------------------------------------------+