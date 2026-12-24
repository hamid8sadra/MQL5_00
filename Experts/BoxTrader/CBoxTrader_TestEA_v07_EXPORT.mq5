//+------------------------------------------------------------------+
//| CBoxTrader_TestEA.mq5                                            |
//| Minimal Visual Strategy Tester for CBoxTrader v7                 |
//+------------------------------------------------------------------+
#property strict
#property version "7.01"

//+------------------------------------------------------------------+
//| BEGIN inlined CBoxTrader v7 sources (single-file build)          |
//| Source: MQL5\Include\BoxTrader\*.mqh                             |
//+------------------------------------------------------------------+

#include <Trade/Trade.mqh>

//+------------------------------------------------------------------+
//| BEGIN Core/BoxTypes.mqh                                          |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| BoxTypes.mqh                                                     |
//| Shared enumerations, level roles and data structures             |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_TYPES_MQH
#define CBOXTRADER_TYPES_MQH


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
   MODE_0 = 0, // SELL_STOP below and BUY_STOP above PRICE_ZERO
   MODE_1 = 1, // BUY_STOP above PRICE_ZERO
   MODE_2 = 2  // SELL_STOP below PRICE_ZERO
};

//--- MODE_1 / MODE_2 are one-sided variants of MODE_0 and reuse the same
//--- positions_distance_slope and lot_slope progressions.
//--- MODE_1 (MODE_2 is the mirrored opposite):
//---    order levels start at PRICE_ZERO - noise_points
//---    order levels end at PRICE_ZERO + movement_points
//---    the upper boundary mirrors MODE_0, the lower boundary is placed
//---    at PRICE_ZERO - 2 * noise_points
//---    levels already beyond the market price are limit orders
//---    (BUY_LIMIT instead of BUY_STOP); levels too close to PRICE_ZERO
//---    for a pending order must be opened at market price.

//--- Role of a level inside a box
enum EBoxLevelType
{
   LEVEL_NULL = 0,
   LEVEL_BUY_STOP,
   LEVEL_SELL_STOP,
   LEVEL_BOUNDARY_UPPER,
   LEVEL_BOUNDARY_LOWER,
   LEVEL_PRICE_ZERO,

   //--- Order roles added for the one-sided MODE_1 / MODE_2 ladders.
   //--- Appended after the existing values so persisted numbers stay valid.
   LEVEL_BUY_LIMIT,
   LEVEL_SELL_LIMIT,
   LEVEL_BUY_MARKET,
   LEVEL_SELL_MARKET
};

//+------------------------------------------------------------------+
//| Level type helpers                                               |
//+------------------------------------------------------------------+

//--- Names are persisted in the CSV export, keep them stable.
string BoxLevelTypeName(const EBoxLevelType type)
{
   switch(type)
   {
      case LEVEL_BUY_STOP:       return "BUY_STOP";
      case LEVEL_SELL_STOP:      return "SELL_STOP";
      case LEVEL_BUY_LIMIT:      return "BUY_LIMIT";
      case LEVEL_SELL_LIMIT:     return "SELL_LIMIT";
      case LEVEL_BUY_MARKET:     return "BUY_MARKET";
      case LEVEL_SELL_MARKET:    return "SELL_MARKET";
      case LEVEL_BOUNDARY_UPPER: return "BOUNDARY_UPPER";
      case LEVEL_BOUNDARY_LOWER: return "BOUNDARY_LOWER";
      case LEVEL_PRICE_ZERO:     return "PRICE_ZERO";
      default:                   return "";
   }
}

bool BoxLevelTypeIsTradable(const EBoxLevelType type)
{
   return (type == LEVEL_BUY_STOP || type == LEVEL_SELL_STOP ||
           type == LEVEL_BUY_LIMIT || type == LEVEL_SELL_LIMIT ||
           type == LEVEL_BUY_MARKET || type == LEVEL_SELL_MARKET);
}

//--- Pending order: any tradable role except the market ones.
bool BoxLevelTypeIsPending(const EBoxLevelType type)
{
   return (type == LEVEL_BUY_STOP || type == LEVEL_SELL_STOP ||
           type == LEVEL_BUY_LIMIT || type == LEVEL_SELL_LIMIT);
}

//--- Market entry: the level was too close to the market for a pending order.
bool BoxLevelTypeIsMarket(const EBoxLevelType type)
{
   return (type == LEVEL_BUY_MARKET || type == LEVEL_SELL_MARKET);
}

bool BoxLevelTypeIsBuy(const EBoxLevelType type)
{
   return (type == LEVEL_BUY_STOP || type == LEVEL_BUY_LIMIT ||
           type == LEVEL_BUY_MARKET);
}

bool BoxLevelTypeIsSell(const EBoxLevelType type)
{
   return (type == LEVEL_SELL_STOP || type == LEVEL_SELL_LIMIT ||
           type == LEVEL_SELL_MARKET);
}

bool BoxLevelTypeIsBoundary(const EBoxLevelType type)
{
   return (type == LEVEL_BOUNDARY_UPPER || type == LEVEL_BOUNDARY_LOWER);
}

//+------------------------------------------------------------------+
//| Data structures                                                  |
//+------------------------------------------------------------------+

struct SBoxLevel
{
   double         price;
   ulong          order_ticket;
   ulong          position_id;
   double         profit;

   EBoxLevelType  type;
   string         position_type;   // BoxLevelTypeName(type), kept for compatibility

   double         realized_profit;
   datetime       execution_time;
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
   int noise_points;
   int movement_points;

   EBoxLevelsMode levels_mode;

   double positions_distance_slope;
   double lot_slope;

   SBoxLevel levels[];

   EBoxExitMode exit_mode;

   double box_profit;
   double box_profit_max;          // box profit if price reaches the upper boundary
   double box_profit_min;          // box profit if price reaches the lower boundary
   double box_stop_lost;
   double box_target_profit;

   EBoxStatus box_status;
};

bool BoxLevelIsTradable(const SBoxLevel &level)
{
   return BoxLevelTypeIsTradable(level.type);
}

#endif // CBOXTRADER_TYPES_MQH
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| END Core/BoxTypes.mqh                                            |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| BEGIN Core/CBoxMarket.mqh                                        |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| CBoxMarket.mqh                                                   |
//| Symbol, price and volume helpers                                 |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_MARKET_MQH
#define CBOXTRADER_MARKET_MQH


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

//+------------------------------------------------------------------+
//| END Core/CBoxMarket.mqh                                          |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| BEGIN Core/CBoxLayout.mqh                                        |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| CBoxLayout.mqh                                                   |
//| Pure box level planning: spacing math, prices, lots, boundaries  |
//| No trading, no drawing, no chart state                           |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_LAYOUT_MQH
#define CBOXTRADER_LAYOUT_MQH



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

//+------------------------------------------------------------------+
//| END Core/CBoxLayout.mqh                                          |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| BEGIN Core/CBoxPainter.mqh                                       |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| CBoxPainter.mqh                                                  |
//| Chart objects for boxes: levels, border and profit label          |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_PAINTER_MQH
#define CBOXTRADER_PAINTER_MQH



class CBoxPainter
{
private:

   int  m_magic_number;
   int  m_levels_length;
   int  m_levels_width;
   int  m_border_width;
   int  m_font_size;

   bool m_draw_lines;

   //--- Object names are keyed by magic and creation time so a box keeps
   //--- its visuals while it moves through the history slots.
   string Prefix(const SBoxData &box)
   {
      return StringFormat("CBT_%d_%I64d_",
                          m_magic_number,
                          (long)box.created_time);
   }

   datetime LineEnd(const datetime start)
   {
      int seconds = PeriodSeconds(_Period);

      if(seconds <= 0)
         seconds = 60;

      return start + seconds * MathMax(1, m_levels_length);
   }

   //--- Yellow-ish accent for the PRICE_ZERO reference level and the
   //--- boundary levels with their profit labels.
   color AccentColor()
   {
      return clrGold;
   }

   color LevelColor(const SBoxLevel &level)
   {
      if(level.type == LEVEL_PRICE_ZERO)
         return AccentColor();

      if(BoxLevelTypeIsBoundary(level.type))
         return AccentColor();

      if(level.profit > 0.0)
         return clrDodgerBlue;

      if(level.profit < 0.0)
         return clrRed;

      return clrGray;
   }

   color LevelTextColor(const SBoxLevel &level)
   {
      if(BoxLevelTypeIsBoundary(level.type))
         return AccentColor();

      return LevelColor(level);
   }

   //--- The box profit label stays tied to the input font size but is
   //--- rendered slightly larger and bold so it reads as the box header.
   int LabelFontSize()
   {
      return m_font_size + 2;
   }

   //--- Profit label sits one box height above the upper boundary so it
   //--- never collides with the level lines.
   double LabelPrice(const SBoxData &box)
   {
      double point = CBoxMarket::Point(box.symbol);

      for(int i = 0; i < ArraySize(box.levels); i++)
      {
         if(box.levels[i].type != LEVEL_BOUNDARY_UPPER)
            continue;

         if(box.levels[i].price > 0.0 && point > 0.0)
            return box.levels[i].price + (double)box.movement_points * point;

         break;
      }

      double price = ChartGetDouble(0, CHART_PRICE_MAX);

      if(price <= 0.0)
         price = CBoxMarket::Ask(box.symbol);

      return price;
   }

   //--- Boundary labels show the projected box profit at that edge.
   string LevelText(const SBoxData &box, const int level_index)
   {
      SBoxLevel level = box.levels[level_index];

      if(level.type == LEVEL_BOUNDARY_UPPER)
         return DoubleToString(box.box_profit_max, 2);

      if(level.type == LEVEL_BOUNDARY_LOWER)
         return DoubleToString(box.box_profit_min, 2);

      string text = level.position_type;

      if(level.type != LEVEL_PRICE_ZERO)
         text += " " + DoubleToString(level.profit, 2);

      return text;
   }

   void DrawLevel(const SBoxData &box, const int level_index)
   {
      string prefix = Prefix(box);

      string line_name = prefix + "LEVEL_" +
                         IntegerToString(level_index);

      string text_name = prefix + "TEXT_" +
                         IntegerToString(level_index);

      datetime start = box.created_time;
      datetime end   = LineEnd(start);
      double   price = box.levels[level_index].price;

      if(ObjectFind(0, line_name) < 0)
      {
         ObjectCreate(0, line_name, OBJ_TREND, 0,
                      start, price, end, price);
      }

      ObjectMove(0, line_name, 0, start, price);
      ObjectMove(0, line_name, 1, end, price);

      color c = LevelColor(box.levels[level_index]);

      ObjectSetInteger(0, line_name, OBJPROP_COLOR, c);
      ObjectSetInteger(0, line_name, OBJPROP_WIDTH, m_levels_width);
      ObjectSetInteger(0, line_name, OBJPROP_STYLE, STYLE_DOT);
      ObjectSetInteger(0, line_name, OBJPROP_RAY_LEFT, false);
      ObjectSetInteger(0, line_name, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, line_name, OBJPROP_BACK, true);
      ObjectSetInteger(0, line_name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, line_name, OBJPROP_HIDDEN, true);

      //--- PRICE_ZERO is a plain reference line: no text label.
      if(box.levels[level_index].type == LEVEL_PRICE_ZERO)
         return;

      if(ObjectFind(0, text_name) < 0)
         ObjectCreate(0, text_name, OBJ_TEXT, 0, start, price);

      ObjectMove(0, text_name, 0, start, price);

      ObjectSetString(0, text_name, OBJPROP_TEXT,
                      LevelText(box, level_index));
      ObjectSetInteger(0, text_name, OBJPROP_COLOR,
                      LevelTextColor(box.levels[level_index]));
      ObjectSetInteger(0, text_name, OBJPROP_FONTSIZE, m_font_size);
      ObjectSetInteger(0, text_name, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0, text_name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, text_name, OBJPROP_HIDDEN, true);
   }

public:

   CBoxPainter()
   {
      m_magic_number  = 0;
      m_levels_length = 30;
      m_levels_width  = 1;
      m_border_width  = 1;
      m_font_size     = 8;
      m_draw_lines    = true;
   }

   //--- Settings

   void Configure(const int magic_number,
                  const int levels_length,
                  const int levels_width,
                  const int border_width,
                  const int font_size)
   {
      m_magic_number  = magic_number;
      m_levels_length = MathMax(1, levels_length);
      m_levels_width  = MathMax(1, levels_width);
      m_border_width  = MathMax(1, border_width);
      m_font_size     = MathMax(1, font_size);
   }

   bool DrawLines() { return m_draw_lines; }
   void SetDrawLines(const bool value) { m_draw_lines = value; }

   int GetLevelsLength() { return m_levels_length; }
   void SetLevelsLength(const int value)
   {
      m_levels_length = MathMax(1, value);
   }

   int GetLevelsWidth() { return m_levels_width; }
   void SetLevelsWidth(const int value)
   {
      m_levels_width = MathMax(1, value);
   }

   int GetBorderWidth() { return m_border_width; }
   void SetBorderWidth(const int value)
   {
      m_border_width = MathMax(1, value);
   }

   int GetFontSize() { return m_font_size; }
   void SetFontSize(const int value)
   {
      m_font_size = MathMax(1, value);
   }

   //--- Objects

   void Draw(const SBoxData &box)
   {
      if(!m_draw_lines)
         return;

      string prefix = Prefix(box);

      string vline = prefix + "VLINE";
      string label = prefix + "LABEL";

      datetime start = box.created_time;

      if(ObjectFind(0, vline) < 0)
         ObjectCreate(0, vline, OBJ_VLINE, 0, start, 0);

      ObjectMove(0, vline, 0, start, 0);

      ObjectSetInteger(0, vline, OBJPROP_COLOR, clrGray);
      ObjectSetInteger(0, vline, OBJPROP_WIDTH, m_border_width);
      ObjectSetInteger(0, vline, OBJPROP_BACK, true);
      ObjectSetInteger(0, vline, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, vline, OBJPROP_HIDDEN, true);

      if(ObjectFind(0, label) < 0)
         ObjectCreate(0, label, OBJ_TEXT, 0,
                      start, LabelPrice(box));

      ObjectSetInteger(0, label, OBJPROP_COLOR, clrGray);
      ObjectSetInteger(0, label, OBJPROP_FONTSIZE, LabelFontSize());
      ObjectSetString(0, label, OBJPROP_FONT, "Arial Bold");
      ObjectSetInteger(0, label, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0, label, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, label, OBJPROP_HIDDEN, true);

      for(int i = 0; i < ArraySize(box.levels); i++)
         DrawLevel(box, i);

      UpdateVisual(box);
   }

   void UpdateVisual(const SBoxData &box)
   {
      if(!m_draw_lines)
         return;

      string prefix = Prefix(box);

      color c = clrGray;

      if(box.box_profit > 0.0)
         c = clrDodgerBlue;
      else if(box.box_profit < 0.0)
         c = clrRed;

      string label = prefix + "LABEL";
      string vline = prefix + "VLINE";

      if(ObjectFind(0, label) >= 0)
      {
         ObjectMove(0, label, 0, box.created_time, LabelPrice(box));

         ObjectSetInteger(0, label, OBJPROP_FONTSIZE, LabelFontSize());
         ObjectSetString(0, label, OBJPROP_FONT, "Arial Bold");

         ObjectSetString(0, label, OBJPROP_TEXT,
                         DoubleToString(box.box_profit, 2) +
                         " - " + IntegerToString(m_magic_number));

         ObjectSetInteger(0, label, OBJPROP_COLOR, c);
      }

      if(ObjectFind(0, vline) >= 0)
         ObjectSetInteger(0, vline, OBJPROP_COLOR, c);

      for(int i = 0; i < ArraySize(box.levels); i++)
      {
         string name = prefix + "LEVEL_" + IntegerToString(i);
         string text_name = prefix + "TEXT_" + IntegerToString(i);

         color level_color = LevelColor(box.levels[i]);

         if(ObjectFind(0, name) >= 0)
            ObjectSetInteger(0, name, OBJPROP_COLOR, level_color);

         if(box.levels[i].type == LEVEL_PRICE_ZERO)
         {
            if(ObjectFind(0, text_name) >= 0)
               ObjectDelete(0, text_name);

            continue;
         }

         if(ObjectFind(0, text_name) >= 0)
         {
            ObjectSetString(0, text_name, OBJPROP_TEXT,
                            LevelText(box, i));
            ObjectSetInteger(0, text_name, OBJPROP_COLOR,
                             LevelTextColor(box.levels[i]));
         }
      }
   }

   //--- Moves the box border to the first execution time.
   void MoveBorder(const SBoxData &box, const datetime time)
   {
      string vline = Prefix(box) + "VLINE";

      if(ObjectFind(0, vline) >= 0)
         ObjectMove(0, vline, 0, time, 0);
   }

   void Delete(const SBoxData &box)
   {
      ObjectsDeleteAll(0, Prefix(box));
   }
};

#endif // CBOXTRADER_PAINTER_MQH
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| END Core/CBoxPainter.mqh                                         |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| BEGIN Core/CBoxDealFeed.mqh                                      |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| CBoxDealFeed.mqh                                                 |
//| Incremental account history reader with a deal cursor            |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_DEALFEED_MQH
#define CBOXTRADER_DEALFEED_MQH


//--- Flat snapshot of one history deal, safe to pass around
struct SBoxDeal
{
   ulong           order_ticket;
   ulong           position_id;
   ENUM_DEAL_ENTRY entry;
   datetime        deal_time;
   double          profit;
};

class CBoxDealFeed
{
private:

   datetime m_from_time;
   long     m_last_time_msc;
   ulong    m_last_ticket;
   bool     m_initialized;

public:

   CBoxDealFeed()
   {
      Reset();
   }

   void Reset()
   {
      m_from_time     = 0;
      m_last_time_msc = 0;
      m_last_ticket   = 0;
      m_initialized   = false;
   }

   //--- Collects deals newer than the last returned one.
   //--- hint_time is the oldest created_time of the tracked boxes and is
   //--- used only for the very first scan.
   bool Collect(const datetime hint_time, SBoxDeal &deals[])
   {
      ArrayResize(deals, 0);

      datetime now = TimeCurrent();

      if(now <= 0)
         return false;

      datetime from_time = m_from_time;

      if(!m_initialized)
      {
         from_time = now;

         if(hint_time > 0 && hint_time < from_time)
            from_time = hint_time;
      }

      if(from_time > now)
         from_time = now;

      if(!HistorySelect(from_time, now))
         return false;

      int total = HistoryDealsTotal();

      long  newest_time   = m_last_time_msc;
      ulong newest_ticket = m_last_ticket;

      for(int i = 0; i < total; i++)
      {
         ulong deal = HistoryDealGetTicket(i);

         if(deal == 0)
            continue;

         long time_msc = HistoryDealGetInteger(deal, DEAL_TIME_MSC);

         if(time_msc < m_last_time_msc ||
            (time_msc == m_last_time_msc && deal <= m_last_ticket))
            continue;

         if(time_msc > newest_time ||
            (time_msc == newest_time && deal > newest_ticket))
         {
            newest_time   = time_msc;
            newest_ticket = deal;
         }

         int count = ArraySize(deals);

         if(ArrayResize(deals, count + 1) != count + 1)
            return false;

         deals[count].order_ticket =
            (ulong)HistoryDealGetInteger(deal, DEAL_ORDER);

         deals[count].position_id =
            (ulong)HistoryDealGetInteger(deal, DEAL_POSITION_ID);

         deals[count].entry =
            (ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal, DEAL_ENTRY);

         deals[count].deal_time =
            (datetime)HistoryDealGetInteger(deal, DEAL_TIME);

         deals[count].profit =
            HistoryDealGetDouble(deal, DEAL_PROFIT) +
            HistoryDealGetDouble(deal, DEAL_SWAP) +
            HistoryDealGetDouble(deal, DEAL_COMMISSION) +
            HistoryDealGetDouble(deal, DEAL_FEE);
      }

      m_last_time_msc = newest_time;
      m_last_ticket   = newest_ticket;
      m_from_time     = now - 1;
      m_initialized   = true;

      return true;
   }
};

#endif // CBOXTRADER_DEALFEED_MQH
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| END Core/CBoxDealFeed.mqh                                        |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| BEGIN Core/CBoxCsv.mqh                                           |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| CBoxCsv.mqh                                                      |
//| CSV export of closed box history                                 |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_CSV_MQH
#define CBOXTRADER_CSV_MQH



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

//+------------------------------------------------------------------+
//| END Core/CBoxCsv.mqh                                             |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| BEGIN CBoxTrader_v07.mqh                                         |
//+------------------------------------------------------------------+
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

//+------------------------------------------------------------------+
//| END CBoxTrader_v07.mqh                                           |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| END inlined CBoxTrader v7 sources                                |
//+------------------------------------------------------------------+

#property description "Refactored CBoxTrader v7 test EA"

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+

//input group "=== CBoxTrader Configuration ==="
 int    InpMagicNumber          = 1234;
 string InpComment              = "";

input group "=== Drawing Settings ==="
 int    InpBoxLevelsLength      = 30;
 int    InpBoxLevelsWidth       = 1;
 int    InpBoxBorderWidth       = 1;
 int    InpBoxFontSize          = 8;
input bool   InpDrawLines            = true;
input bool   InpShowHistory          = true;
input int    InpHistorySize          = 3;

input group "=== Trading Settings ==="
 string InpSymbol               = "";
input double InpLot                  = 0.05;
input double InpLotSlope             = 1.0;
 string InpOpeningFiltersNames  = "";
 string InpClosingFiltersNames  = "";
input int    InpNoisePoints         = 100;
input int    InpMovementPoints       = 600;
input int    InpNumberOfPositions    = 4;
input double InpPositionsDistanceSlope = 1.0;

input group "=== Box Exit Settings ==="
input EBoxExitMode InpInitialExitMode = EXIT_BY_BOUNDARY;
input double InpBoxStopLost           = 2.0;
input double InpBoxTargetProfit       = 10.0;

 //group "=== Indicator Settings ==="


//+------------------------------------------------------------------+
//| Constants                                                        |
//+------------------------------------------------------------------+

#define BUTTON_PLACE_CLOSE   "CBT_TEST_PLACE_CLOSE"
#define BUTTON_STOP_LOST     "CBT_TEST_STOP_LOST"
#define BUTTON_PROFIT        "CBT_TEST_PROFIT"
#define BUTTON_BOUNDARY_EXIT "CBT_TEST_BOUNDARY_EXIT"

//--- Arrow keys place a box in the selected levels mode, or close the
//--- active box when it already runs in that mode. Letters switch the
//--- exit mode.


#define KEY_0    48
#define KEY_1    49
#define KEY_2    50
#define KEY_NUMPAD0         96
#define KEY_NUMPAD1         97
#define KEY_NUMPAD2         98

#define KEY_MODE_0      KEY_0
#define KEY_MODE_0_ALT  KEY_NUMPAD0
#define KEY_MODE_1      KEY_1
#define KEY_MODE_1_ALT  KEY_NUMPAD1
#define KEY_MODE_2      KEY_2
#define KEY_MODE_2_ALT  KEY_NUMPAD2

#define KEY_STOP_LOST   83   // 'S'
#define KEY_PROFIT      80   // 'P'
#define KEY_BOUNDARY    66   // 'B'

//+------------------------------------------------------------------+
//| Global state                                                     |
//+------------------------------------------------------------------+

CBoxTrader g_box_trader;

string   g_symbol = "";
string   g_last_operation = "Not started";
datetime g_last_operation_time = 0;

ulong g_last_mode0_press_ms = 0;
ulong g_last_mode1_press_ms = 0;
ulong g_last_mode2_press_ms = 0;
ulong g_last_stop_press_ms = 0;
ulong g_last_profit_press_ms = 0;
ulong g_last_boundary_press_ms = 0;

//--- Levels mode of a box waiting to be planted once the previously
//--- closed box has left the active slot. -1 means nothing is pending.
int g_pending_levels_mode = -1;

EBoxExitMode g_exit_mode = EXIT_BY_BOUNDARY;

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+

bool GetCurrentBox(SBoxData &box)
{
   if(g_box_trader.GetBoxData(1, box))
      return true;

   return g_box_trader.GetBoxData(0, box);
}

bool HasActiveTrades()
{
   SBoxData box;
   return GetCurrentBox(box);
}

string LevelsModeToString(const EBoxLevelsMode mode)
{
   switch(mode)
   {
      case MODE_1:
         return "MODE_1";

      case MODE_2:
         return "MODE_2";

      default:
         return "MODE_0";
   }
}

void GetTradeCounts(int &position_count, int &order_count)
{
   position_count = 0;
   order_count = 0;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;

      if((int)PositionGetInteger(POSITION_MAGIC) == InpMagicNumber &&
         PositionGetString(POSITION_SYMBOL) == g_symbol)
      {
         position_count++;
      }
   }

   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      ulong ticket = OrderGetTicket(i);
      if(ticket == 0)
         continue;

      if((int)OrderGetInteger(ORDER_MAGIC) == InpMagicNumber &&
         OrderGetString(ORDER_SYMBOL) == g_symbol)
      {
         order_count++;
      }
   }
}

string BoxStatusToString(const EBoxStatus status)
{
   switch(status)
   {
      case BOX_STATUS_OPENED:
         return "OPENED";

      case BOX_STATUS_CLOSED_BY_STOP_LOST_EXIT:
         return "CLOSED: STOP LOSS";

      case BOX_STATUS_CLOSED_BY_TARGET_PROFIT_EXIT:
         return "CLOSED: TARGET PROFIT";

      case BOX_STATUS_CLOSED_BY_BOUNDARY_EXIT:
         return "CLOSED: BOUNDARY";

      case BOX_STATUS_CLOSED_MANUALLY:
         return "CLOSED: MANUALLY";

      default:
         return "NULL";
   }
}

string ExitModeToString(const EBoxExitMode mode)
{
   switch(mode)
   {
      case EXIT_BY_STOP_LOST:
         return "STOP LOSS";

      case EXIT_BY_TARGET_PROFIT:
         return "TARGET PROFIT";

      case EXIT_BY_BOUNDARY:
         return "BOUNDARY";

      default:
         return "OFF";
   }
}

//+------------------------------------------------------------------+
//| Chart buttons                                                    |
//+------------------------------------------------------------------+

bool CreateButton(const string name,
                  const string text,
                  const int x,
                  const int y,
                  const int width,
                  const color background)
{
   if(ObjectFind(0, name) >= 0)
      ObjectDelete(0, name);

   if(!ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0))
   {
      Print("TestEA: Cannot create button ", name,
            ". Error=", GetLastError());
      return false;
   }

   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, width);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, 40);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 10);
   ObjectSetString(0, name, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, name, OBJPROP_COLOR, clrWhite);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, background);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, clrDarkGray);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, true);
   ObjectSetInteger(0, name, OBJPROP_SELECTED, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, false);
   ObjectSetInteger(0, name, OBJPROP_STATE, false);
   ObjectSetString(0, name, OBJPROP_TEXT, text);

   return true;
}

bool CreateButtons()
{
   if(!CreateButton(BUTTON_PLACE_CLOSE, "PLACE", 100, 30, 130,
                    clrForestGreen))
      return false;

   if(!CreateButton(BUTTON_STOP_LOST, "STOP LOSS: OFF", 240, 30, 150,
                    clrDimGray))
      return false;

   if(!CreateButton(BUTTON_PROFIT, "PROFIT EXIT: OFF", 400, 30, 150,
                    clrDimGray))
      return false;

   if(!CreateButton(BUTTON_BOUNDARY_EXIT, "BOUNDARY EXIT: OFF",
                    560, 30, 180, clrDimGray))
      return false;

   UpdateButtons();
   return true;
}

void UpdateButtons()
{
   bool has_box = HasActiveTrades();

   bool stop_lost_on = (g_exit_mode == EXIT_BY_STOP_LOST);
   bool profit_on = (g_exit_mode == EXIT_BY_TARGET_PROFIT);
   bool boundary_on = (g_exit_mode == EXIT_BY_BOUNDARY);

   if(ObjectFind(0, BUTTON_PLACE_CLOSE) >= 0)
   {
      ObjectSetString(0, BUTTON_PLACE_CLOSE, OBJPROP_TEXT,
                      //has_box ? "(↑↓←→) CLOSE" : "(↑↓←→) PLACE");
                      has_box ? "(0,1,2) CLOSE" : "(0,1,2) PLACE");
      ObjectSetInteger(0, BUTTON_PLACE_CLOSE, OBJPROP_BGCOLOR,
                       has_box ? clrFireBrick : clrForestGreen);
      ObjectSetInteger(0, BUTTON_PLACE_CLOSE, OBJPROP_STATE, false);
   }

   if(ObjectFind(0, BUTTON_STOP_LOST) >= 0)
   {
      ObjectSetString(0, BUTTON_STOP_LOST, OBJPROP_TEXT,
                      stop_lost_on ? "(S) STOP LOSS: ON" : "(S) STOP LOSS: OFF");
      ObjectSetInteger(0, BUTTON_STOP_LOST, OBJPROP_BGCOLOR,
                       stop_lost_on ? clrRed : clrDimGray);
      ObjectSetInteger(0, BUTTON_STOP_LOST, OBJPROP_STATE,
                       stop_lost_on);
   }

   if(ObjectFind(0, BUTTON_PROFIT) >= 0)
   {
      ObjectSetString(0, BUTTON_PROFIT, OBJPROP_TEXT,
                      profit_on ? "(P) PROFIT EXIT: ON" : "(P) PROFIT EXIT: OFF");
      ObjectSetInteger(0, BUTTON_PROFIT, OBJPROP_BGCOLOR,
                       profit_on ? clrDarkGreen : clrDimGray);
      ObjectSetInteger(0, BUTTON_PROFIT, OBJPROP_STATE, profit_on);
   }

   if(ObjectFind(0, BUTTON_BOUNDARY_EXIT) >= 0)
   {
      ObjectSetString(0, BUTTON_BOUNDARY_EXIT, OBJPROP_TEXT,
                      boundary_on ? "(B) BOUNDARY EXIT: ON"
                                  : "(B) BOUNDARY EXIT: OFF");
      ObjectSetInteger(0, BUTTON_BOUNDARY_EXIT, OBJPROP_BGCOLOR,
                       boundary_on ? clrDarkOrange : clrDimGray);
      ObjectSetInteger(0, BUTTON_BOUNDARY_EXIT, OBJPROP_STATE,
                       boundary_on);
   }

   ChartRedraw();
}

//+------------------------------------------------------------------+
//| Status display                                                   |
//+------------------------------------------------------------------+

void UpdateStatus()
{
   SBoxData box;
   bool has_box = GetCurrentBox(box);

   int positions = 0;
   int orders = 0;
   GetTradeCounts(positions, orders);

   int digits = (int)SymbolInfoInteger(g_symbol, SYMBOL_DIGITS);

   string operation_time = "N/A";
   if(g_last_operation_time > 0)
   {
      operation_time = TimeToString(g_last_operation_time,
                                    TIME_DATE | TIME_SECONDS);
   }

   string status = "CBoxTrader Test EA\n";
   status += "------------------------------\n";
   status += "Symbol: " + g_symbol + "\n";
   status += "Magic: " + IntegerToString(InpMagicNumber) + "\n";
   status += "Box: " + (has_box ? BoxStatusToString(box.box_status)
                                : "NO OPEN BOX") + "\n";
   status += "Open positions: " + IntegerToString(positions) + "\n";
   status += "Pending orders: " + IntegerToString(orders) + "\n";
   status += "Exit mode: " + ExitModeToString(g_exit_mode) + "\n";
   status += "Levels mode: " +
             LevelsModeToString(has_box ? box.levels_mode
                                        : g_box_trader.GetLevelsMode()) + "\n";

   if(has_box)
   {
      status += "Box profit: " + DoubleToString(box.box_profit, 2) + "\n";
      status += "Levels: " + IntegerToString(ArraySize(box.levels)) + "\n";
      status += "Stop-loss: " + DoubleToString(box.box_stop_lost, 2) + "\n";
      status += "Target profit: " +
                DoubleToString(box.box_target_profit, 2) + "\n";
      status += "Movement points: " + IntegerToString(box.movement_points) + "\n";
      status += "Positions: " +
                IntegerToString(box.number_of_positions) + "\n";

      if(ArraySize(box.levels) > 0)
      {
         status += "First level: " +
                   DoubleToString(box.levels[0].price, digits) + "\n";
      }
   }

   status += "------------------------------\n";
   status += "Last operation: " + g_last_operation + "\n";
   status += "Operation time: " + operation_time + "\n";
   status += "------------------------------\n";
   status += "RIGHT: MODE_0   UP: MODE_1   DOWN: MODE_2\n";
   status += "S: STOP LOSS   P: PROFIT EXIT   B: BOUNDARY EXIT";

   Comment(status);
   UpdateButtons();
}

//+------------------------------------------------------------------+
//| Place a box                                                      |
//+------------------------------------------------------------------+

bool PlaceBox()
{
   return g_box_trader.PlantPositions();
}

//+------------------------------------------------------------------+
//| User actions                                                     |
//+------------------------------------------------------------------+

void HandlePlaceClose()
{
   if(HasActiveTrades())
   {
      Print("TestEA: Manual close requested.");

      if(g_box_trader.CloseCurrentBox())
         g_last_operation = "Manual CLOSE requested";
      else
         g_last_operation = "Manual CLOSE failed";
   }
   else
   {
      if(PlaceBox())
      {
         g_last_operation = "PLACE accepted";
         Print("TestEA: Box placement requested.");
      }
      else
      {
         g_last_operation = "PLACE failed";
         Print("TestEA: Box placement failed.");
      }
   }

   g_last_operation_time = TimeCurrent();
   UpdateStatus();
}

//--- Plants the box remembered by g_pending_levels_mode.
//--- CBoxTrader releases the active box slot only on the next OnTick(),
//--- so a placement requested right after a close is retried there.
bool TryPlantPendingLevelsMode()
{
   if(g_pending_levels_mode < 0)
      return false;

   //--- The closed box still occupies the active slot; retry on next tick.
   if(HasActiveTrades())
   {
      g_last_operation = "PLACE pending: " +
         LevelsModeToString((EBoxLevelsMode)g_pending_levels_mode);
      return false;
   }

   EBoxLevelsMode mode = (EBoxLevelsMode)g_pending_levels_mode;
   g_pending_levels_mode = -1;

   //--- The key selects the levels mode of the box being planted.
   g_box_trader.SetLevelsMode(mode);

   if(!g_box_trader.PlantPositions())
   {
      Print("TestEA: Box placement failed in ", LevelsModeToString(mode));
      g_last_operation = "PLACE failed: " + LevelsModeToString(mode);
      return false;
   }

   Print("TestEA: Box placement requested in ", LevelsModeToString(mode));
   g_last_operation = "PLACE accepted: " + LevelsModeToString(mode);
   return true;
}

//--- Right / Up / Down arrow: one key per levels mode.
//---    no active box            -> place a box in requested_mode
//---    active box in same mode   -> close that box
//---    active box in other mode  -> close it, then place requested_mode
void HandleLevelsModeKey(const EBoxLevelsMode requested_mode,
                         ulong &last_press_ms)
{
   if(IsDebounced(last_press_ms))
      return;

   SBoxData box;
   bool has_box = GetCurrentBox(box);

   //--- Same mode already running: the key works as a close command.
   if(has_box && box.levels_mode == requested_mode)
   {
      Print("TestEA: Manual close of box in ",
            LevelsModeToString(requested_mode));

      g_pending_levels_mode = -1;

      if(g_box_trader.CloseCurrentBox())
         g_last_operation = "CLOSED " + LevelsModeToString(requested_mode);
      else
         g_last_operation = "Manual CLOSE failed";

      g_last_operation_time = TimeCurrent();
      UpdateStatus();
      return;
   }

   //--- Any other active box is closed first, whatever its levels mode.
   if(has_box)
   {
      Print("TestEA: Closing box in ", LevelsModeToString(box.levels_mode),
            " before placing ", LevelsModeToString(requested_mode));

      if(!g_box_trader.CloseCurrentBox())
      {
         g_pending_levels_mode = -1;
         g_last_operation = "Manual CLOSE failed";
         g_last_operation_time = TimeCurrent();
         UpdateStatus();
         return;
      }
   }

   g_pending_levels_mode = (int)requested_mode;

   //--- Placement may be deferred by one tick when a box was just closed.
   TryPlantPendingLevelsMode();

   g_last_operation_time = TimeCurrent();
   UpdateStatus();
}

void HandleExitModeToggle(const EBoxExitMode requested_mode)
{
   if(g_exit_mode == requested_mode)
      g_exit_mode = EXIT_NULL;
   else
      g_exit_mode = requested_mode;

   g_box_trader.SetExitMode(g_exit_mode);

   Print("TestEA: Exit mode ", ExitModeToString(g_exit_mode));

   g_last_operation = "Exit mode: " + ExitModeToString(g_exit_mode);
   g_last_operation_time = TimeCurrent();

   UpdateStatus();
}

void HandleButtonClick(const string name)
{
   if(name == BUTTON_PLACE_CLOSE)
      HandlePlaceClose();
   else if(name == BUTTON_STOP_LOST)
      HandleExitModeToggle(EXIT_BY_STOP_LOST);
   else if(name == BUTTON_PROFIT)
      HandleExitModeToggle(EXIT_BY_TARGET_PROFIT);
   else if(name == BUTTON_BOUNDARY_EXIT)
      HandleExitModeToggle(EXIT_BY_BOUNDARY);

   UpdateStatus();
}

//+------------------------------------------------------------------+
//| Keyboard debounce                                                |
//+------------------------------------------------------------------+

bool IsDebounced(ulong &last_press_ms)
{
   ulong now_ms = GetTickCount64();

   if(last_press_ms > 0 && now_ms - last_press_ms < 350)
      return true;

   last_press_ms = now_ms;
   return false;
}

//+------------------------------------------------------------------+
//| Indicators                                                       |
//+------------------------------------------------------------------+

//--- Indicator handles are created once in OnInit and released in
//--- OnDeinit, so the EA never opens them per tick.
int g_indicator_handles[];

void CreateIndicators()
{
   ArrayResize(g_indicator_handles, 0);

   //--- Add indicator handles here, for example:
   //--- int handle = iMA(g_symbol, _Period, 14, 0, MODE_EMA, PRICE_CLOSE);
   //--- if(handle == INVALID_HANDLE)
   //--- {
   //---    Print("TestEA: Cannot create indicator handle.");
   //---    return;
   //--- }
   //--- int count = ArraySize(g_indicator_handles);
   //--- if(ArrayResize(g_indicator_handles, count + 1) == count + 1)
   //---    g_indicator_handles[count] = handle;
   
}

void ReleaseIndicators()
{
   for(int i = 0; i < ArraySize(g_indicator_handles); i++)
   {
      if(g_indicator_handles[i] != INVALID_HANDLE)
         IndicatorRelease(g_indicator_handles[i]);
   }

   ArrayResize(g_indicator_handles, 0);
}

//+------------------------------------------------------------------+
//| License check                                                    |
//+------------------------------------------------------------------+

//=============================================================================== CheckLicense START
bool CheckLicense()
{
   // Expiration date
   if(TimeLocal() >= D'2027.01.30 00:00')
   {
      //Print("License expired.");
      return false;
   }

   // Tester or Demo only
//   bool is_tester = MQLInfoInteger(MQL_TESTER);
//   bool is_demo   = AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO;
//
//   if(!is_tester && !is_demo)
//   {
//      Print("Real accounts are not supported.");
//      return false;
//   }

   return true;
}
//=============================================================================== CheckLicense END

//+------------------------------------------------------------------+
//| Expert events                                                    |
//+------------------------------------------------------------------+

int OnInit()
{
   if(!CheckLicense()){return INIT_FAILED;} // CheckLicense

   g_symbol = (InpSymbol == "") ? _Symbol : InpSymbol;

   if(!SymbolSelect(g_symbol, true))
   {
      Print("TestEA: Cannot select symbol ", g_symbol);
      return INIT_FAILED;
   }

   g_exit_mode = InpInitialExitMode;

   g_box_trader.OnCreate(
      InpMagicNumber,
      InpComment,
      InpBoxLevelsLength,
      InpBoxLevelsWidth,
      InpBoxBorderWidth,
      InpBoxFontSize,
      InpDrawLines,
      InpShowHistory,
      InpHistorySize,
      g_symbol,
      InpLot,
      InpOpeningFiltersNames,
      InpClosingFiltersNames,
      InpNumberOfPositions,
      InpMovementPoints,
      InpNoisePoints,
      MODE_0,
      InpPositionsDistanceSlope,
      InpLotSlope,
      g_exit_mode,
      InpBoxStopLost,
      InpBoxTargetProfit
   );

   if(!CreateButtons())
      return INIT_FAILED;

   CreateIndicators();

   g_last_operation = "Initialized";
   g_last_operation_time = TimeCurrent();

   UpdateStatus();

   Print("CBoxTrader Test EA initialized. Symbol=", g_symbol,
         " Magic=", InpMagicNumber);

   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   ObjectDelete(0, BUTTON_PLACE_CLOSE);
   ObjectDelete(0, BUTTON_STOP_LOST);
   ObjectDelete(0, BUTTON_PROFIT);
   ObjectDelete(0, BUTTON_BOUNDARY_EXIT);

   ReleaseIndicators();

   Comment("");
   ChartRedraw();

   Print("CBoxTrader Test EA deinitialized. Reason=", reason);
}

void OnTick()
{
   g_box_trader.OnTick();

   //--- A close+place request waits for the box slot to be released.
   if(g_pending_levels_mode >= 0)
   {
      TryPlantPendingLevelsMode();
      g_last_operation_time = TimeCurrent();
   }
   UpdateStatus();
}

void OnChartEvent(const int id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
{
   if(id == CHARTEVENT_OBJECT_CLICK)
   {
      HandleButtonClick(sparam);
      return;
   }

   if(id != CHARTEVENT_KEYDOWN)
      return;

   int key = (int)lparam;

   if(key == KEY_MODE_0 || key == KEY_MODE_0_ALT)
   {
      HandleLevelsModeKey(MODE_0, g_last_mode0_press_ms);
   }
   else if(key == KEY_MODE_1 || key == KEY_MODE_1_ALT)
   {
      HandleLevelsModeKey(MODE_1, g_last_mode1_press_ms);
   }
   else if(key == KEY_MODE_2 || key == KEY_MODE_2_ALT)
   {
      HandleLevelsModeKey(MODE_2, g_last_mode2_press_ms);
   }
   else if(key == KEY_STOP_LOST)
   {
      if(!IsDebounced(g_last_stop_press_ms))
         HandleExitModeToggle(EXIT_BY_STOP_LOST);
   }
   else if(key == KEY_PROFIT)
   {
      if(!IsDebounced(g_last_profit_press_ms))
         HandleExitModeToggle(EXIT_BY_TARGET_PROFIT);
   }
   else if(key == KEY_BOUNDARY)
   {
      if(!IsDebounced(g_last_boundary_press_ms))
         HandleExitModeToggle(EXIT_BY_BOUNDARY);
   }
}
//+------------------------------------------------------------------++