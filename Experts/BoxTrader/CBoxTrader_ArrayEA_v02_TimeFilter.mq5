//+------------------------------------------------------------------+
//|                                               CBoxTrader_ArrayEA.mq5
//| Creates and manages an array of independent CBoxTrader instances.
//+------------------------------------------------------------------+
#property strict
#property version   "1.10"

#include <BoxTrader\CBoxTrader_05_Optimized.mqh>
#include <CTimeFilter.mqh>

//+------------------------------------------------------------------+
//| EA settings                                                       |
//+------------------------------------------------------------------+
input group "=== EA Settings ==="
input int  InpFirstMagicNumber       = 1000;
input int  InpArraySize              = 20;
input int  InpCyclesDistance         = 15;
input int  InpCyclesShift            = 0;
input int  InpMaxRandomDelaySeconds  = 0;
input bool InpSaveToCsv              = true;

//+------------------------------------------------------------------+
//| Time filter settings                                              |
//+------------------------------------------------------------------+
input group "=== Time Filter ==="
input int InpTradingStartHour        = 0;
input int InpTradingStartMinute      = 0;
input int InpTradingDurationMinutes  = 1440;

input int InpBlockedStartHour1       = 0;
input int InpBlockedStartMinute1     = 0;
input int InpBlockedDurationMinutes1 = 0;

input int InpBlockedStartHour2       = 0;
input int InpBlockedStartMinute2     = 0;
input int InpBlockedDurationMinutes2 = 0;

//+------------------------------------------------------------------+
//| CBoxTrader drawing settings                                      |
//+------------------------------------------------------------------+
input group "=== CBoxTrader Configuration ==="
input bool InpDrawLines              = false;

//+------------------------------------------------------------------+
//| Trading settings                                                  |
//+------------------------------------------------------------------+
input group "=== Trading Settings ==="
input double InpLot                    = 0.1;
input int    InpFirstStartPoints       = 50;
input int    InpNumberOfPositions      = 5;
input double InpPositionsDistanceSlope = 1.0;
input double InpLotSlope               = 1.0;

input group "=== Exit Settings ==="
input bool   InpStopLostExit         = false;
input double InpBoxStopLost          = 10.0;
input bool   InpTargetProfitExit     = false;
input double InpBoxTargetProfit      = 10.0;
input bool   InpBoundaryExit         = true;

// The class uses this value as the gap between consecutive levels.
// It defaults to twice the first offset, as requested.
int g_positionsDistancePoints = 0;

//+------------------------------------------------------------------+
//| Runtime state                                                     |
//+------------------------------------------------------------------+
CBoxTrader *g_boxTraders[];
CTimeFilter g_timeFilter;

int      g_completedBars       = 0;
datetime g_lastBarOpenTime     = 0;
int      g_scheduledBarCount   = -1;
uint     g_plantingDelayMillis = 0;
uint     g_plantingReadyAt     = 0;
bool     g_plantingPending     = false;

//+------------------------------------------------------------------+
//| Check whether a CBoxTrader instance currently owns an open box.  |
//+------------------------------------------------------------------+
bool IsTraderBusy(const int traderIndex)
{
   SBoxData currentBoxData;
   return g_boxTraders[traderIndex].GetBoxData(currentBoxData);
}

//+------------------------------------------------------------------+
//| Find the first available instance and plant a box.               |
//+------------------------------------------------------------------+
bool PlantBoxInFirstAvailableTrader()
{
   const string symbol = _Symbol;
   const string filtersNames = "";
   const string filtersValues = "";

   for(int traderIndex = 0; traderIndex < ArraySize(g_boxTraders); traderIndex++)
   {
      if(IsTraderBusy(traderIndex))
         continue;

      const bool planted = g_boxTraders[traderIndex].PlantPositions(
         symbol,
         InpLot,
         filtersNames,
         InpFirstStartPoints,
         g_positionsDistancePoints,
         InpNumberOfPositions,
         filtersValues,
         InpPositionsDistanceSlope,
         InpLotSlope,
         InpStopLostExit,
         InpBoxStopLost,
         InpTargetProfitExit,
         InpBoxTargetProfit,
         InpBoundaryExit
      );

      if(planted)
      {
         Print("CBoxTrader_ArrayEA: Box planted. Array index=", traderIndex,
               ", magic=", InpFirstMagicNumber + traderIndex);
         return true;
      }

      // A failed planting attempt is not treated as a busy instance.
      // Continue checking later instances in this same cycle.
   }

   Print("CBoxTrader_ArrayEA: No available instance could plant a box this cycle.");
   return false;
}

//+------------------------------------------------------------------+
//| Start a new scheduled planting cycle.                            |
//+------------------------------------------------------------------+
void SchedulePlantingCycle()
{
   g_scheduledBarCount = g_completedBars + InpCyclesShift;

   int randomDelaySeconds = 0;
   if(InpMaxRandomDelaySeconds > 0)
      randomDelaySeconds = MathRand() % (InpMaxRandomDelaySeconds + 1);

   g_plantingDelayMillis = (uint)(randomDelaySeconds * 1000);
   g_plantingPending = true;

   Print("CBoxTrader_ArrayEA: Planting cycle scheduled. Eligible bar count=",
         g_scheduledBarCount, ", random delay=", randomDelaySeconds, " seconds.");
}

//+------------------------------------------------------------------+
//| Detect new chart bars and schedule cycles.                       |
//+------------------------------------------------------------------+
void CheckForNewBar()
{
   const datetime currentBarOpenTime = iTime(_Symbol, _Period, 0);
   if(currentBarOpenTime <= 0 || currentBarOpenTime == g_lastBarOpenTime)
      return;

   g_lastBarOpenTime = currentBarOpenTime;
   g_completedBars++;

   if(g_completedBars % InpCyclesDistance == 0)
      SchedulePlantingCycle();
}

//+------------------------------------------------------------------+
//| Execute a scheduled planting cycle when its bar, delay and       |
//| time-filter conditions are satisfied.                            |
//+------------------------------------------------------------------+
void ProcessScheduledPlanting()
{
   if(!g_plantingPending)
      return;

   if(g_completedBars < g_scheduledBarCount)
      return;

   if(g_plantingReadyAt == 0)
      g_plantingReadyAt = GetTickCount() + g_plantingDelayMillis;

   // Unsigned subtraction remains safe when GetTickCount() wraps.
   if((int)(GetTickCount() - g_plantingReadyAt) < 0)
      return;

   // Keep the cycle pending until an allowed time is reached.
   // Existing boxes continue to be managed regardless of this filter.
   if(!g_timeFilter.IsAllowed())
      return;

   g_plantingPending = false;
   g_plantingReadyAt = 0;
   PlantBoxInFirstAvailableTrader();
}

//+------------------------------------------------------------------+
//| Expert initialization                                             |
//+------------------------------------------------------------------+
int OnInit()
{
   if(InpArraySize <= 0)
   {
      Print("CBoxTrader_ArrayEA: InpArraySize must be greater than zero.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(InpFirstMagicNumber <= 0 ||
      InpFirstMagicNumber + InpArraySize - 1 > 214748364)
   {
      Print("CBoxTrader_ArrayEA: Invalid magic-number range.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(InpCyclesDistance <= 0 || InpCyclesShift < 0 ||
      InpMaxRandomDelaySeconds < 0 || InpMaxRandomDelaySeconds > 86400)
   {
      Print("CBoxTrader_ArrayEA: Invalid cycle or delay settings.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(InpLot <= 0.0 || InpFirstStartPoints <= 0 ||
      InpNumberOfPositions <= 0 ||
      InpPositionsDistanceSlope <= 0.0 || InpLotSlope <= 0.0)
   {
      Print("CBoxTrader_ArrayEA: Invalid trading settings.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(InpFirstStartPoints > 1073741823)
   {
      Print("CBoxTrader_ArrayEA: InpFirstStartPoints is too large.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(InpTradingStartHour < 0 || InpTradingStartHour > 23 ||
      InpTradingStartMinute < 0 || InpTradingStartMinute > 59 ||
      InpTradingDurationMinutes < 0 ||
      InpBlockedStartHour1 < 0 || InpBlockedStartHour1 > 23 ||
      InpBlockedStartMinute1 < 0 || InpBlockedStartMinute1 > 59 ||
      InpBlockedDurationMinutes1 < 0 ||
      InpBlockedStartHour2 < 0 || InpBlockedStartHour2 > 23 ||
      InpBlockedStartMinute2 < 0 || InpBlockedStartMinute2 > 59 ||
      InpBlockedDurationMinutes2 < 0)
   {
      Print("CBoxTrader_ArrayEA: Invalid time-filter settings.");
      return INIT_PARAMETERS_INCORRECT;
   }

   g_timeFilter.Configure(
      InpTradingStartHour,
      InpTradingStartMinute,
      InpTradingDurationMinutes,
      InpBlockedStartHour1,
      InpBlockedStartMinute1,
      InpBlockedDurationMinutes1,
      InpBlockedStartHour2,
      InpBlockedStartMinute2,
      InpBlockedDurationMinutes2
   );

   g_positionsDistancePoints = 2 * InpFirstStartPoints;
   if(g_positionsDistancePoints <= 0)
   {
      Print("CBoxTrader_ArrayEA: Calculated positions distance is invalid.");
      return INIT_PARAMETERS_INCORRECT;
   }

   MathSrand((int)(GetTickCount() ^ (uint)TimeLocal()));

   if(ArrayResize(g_boxTraders, InpArraySize) != InpArraySize)
   {
      Print("CBoxTrader_ArrayEA: Failed to allocate trader array.");
      return INIT_FAILED;
   }

   for(int traderIndex = 0; traderIndex < InpArraySize; traderIndex++)
   {
      g_boxTraders[traderIndex] = new CBoxTrader;
      if(CheckPointer(g_boxTraders[traderIndex]) == POINTER_INVALID)
      {
         Print("CBoxTrader_ArrayEA: Failed to create instance ", traderIndex);
         return INIT_FAILED;
      }

      const int magicNumber = InpFirstMagicNumber + traderIndex;
      g_boxTraders[traderIndex].OnCreate(
         magicNumber,
         IntegerToString(magicNumber),
         200,       // box_levels_length
         1,         // box_levels_width
         1,         // box_border_width
         8,         // box_font_size
         InpDrawLines,
         (InpDrawLines || InpSaveToCsv) // retain box history only when CSV export is enabled
      );
   }

   g_lastBarOpenTime = iTime(_Symbol, _Period, 0);
   g_completedBars = 0;
   g_plantingPending = false;
   g_plantingReadyAt = 0;

   // Timer allows a random seconds delay to elapse even when ticks are sparse.
   EventSetTimer(1);

   Print("CBoxTrader_ArrayEA initialized. Instances=", InpArraySize,
         ", symbol=", _Symbol, ", period=", EnumToString(_Period),
         ", distance=", g_positionsDistancePoints, " points.");

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Expert tick                                                       |
//+------------------------------------------------------------------+
void OnTick()
{
   for(int traderIndex = 0; traderIndex < ArraySize(g_boxTraders); traderIndex++)
   {
      if(CheckPointer(g_boxTraders[traderIndex]) != POINTER_INVALID)
         g_boxTraders[traderIndex].OnTick();
   }

   CheckForNewBar();
   ProcessScheduledPlanting();
}

//+------------------------------------------------------------------+
//| Timer                                                             |
//+------------------------------------------------------------------+
void OnTimer()
{
   CheckForNewBar();
   ProcessScheduledPlanting();
}

//+------------------------------------------------------------------+
//| Expert deinitialization                                           |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   EventKillTimer();

   if(InpSaveToCsv)
   {
      for(int traderIndex = 0; traderIndex < ArraySize(g_boxTraders); traderIndex++)
      {
         if(CheckPointer(g_boxTraders[traderIndex]) == POINTER_INVALID)
            continue;

         if(!g_boxTraders[traderIndex].SaveToCsv())
            Print("CBoxTrader_ArrayEA: CSV export failed for array index ",
                  traderIndex, ", magic=", InpFirstMagicNumber + traderIndex);
      }
   }

   for(int traderIndex = 0; traderIndex < ArraySize(g_boxTraders); traderIndex++)
   {
      if(CheckPointer(g_boxTraders[traderIndex]) != POINTER_INVALID)
      {
         delete g_boxTraders[traderIndex];
         g_boxTraders[traderIndex] = NULL;
      }
   }

   ArrayResize(g_boxTraders, 0);
}
//+------------------------------------------------------------------+
