//+------------------------------------------------------------------+
//| BoxTypes.mqh                                                     |
//| Shared enumerations, level roles and data structures             |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_TYPES_MQH
#define CBOXTRADER_TYPES_MQH

#property strict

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
   MODE_0 = 0, 
   // SELL_STOP below and BUY_STOP above PRICE_ZERO
   MODE_1 = 1, 
   // BUY_STOP above PRICE_ZERO
   MODE_2 = 2, 
   // SELL_STOP below PRICE_ZERO
   MODE_3 = 3  
   // MODE_1 ladder + upper boundary, MODE_2 ladder + lower boundary
};

//--- MODE_3 combines the two one-sided modes in one box:
//---    the MODE_1 buy ladder keeps only its upper boundary, and
//---    the MODE_2 sell ladder keeps only its lower boundary.
//--- The opposite-side boundary each one-sided mode adds on its empty side
//--- is dropped, so the combined box has exactly one boundary per side.

//--- MODE_1 / MODE_2 are one-sided variants of MODE_0 and reuse the same
//--- positions_distance_slope and lot_slope progressions.
//--- MODE_1 (MODE_2 is the mirrored opposite):
//---    the first order level sits at PRICE_ZERO - noise_points
//---    the remaining order levels follow the same geometric progression
//---    up to the upper boundary, which mirrors MODE_0 and sits at
//---    PRICE_ZERO + noise_points + movement_points
//---    the lower boundary is placed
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
   double box_profit_max;          // highest box net profit while the box was open
   double box_profit_min;          // lowest box net profit while the box was open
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
