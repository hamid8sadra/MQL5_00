
//+------------------------------------------------------------------+
//|                            CBoxTrader_ArrayEA_v03_RandomNoise.mq5
//| Creates and manages an array of independent CBoxTrader instances.
//+------------------------------------------------------------------+
#property strict
#property version   "1.00"

#include <BoxTrader\CBoxTrader_05_Optimized.mqh>
#include <BoxTrader\CTimeFilter.mqh>

//+------------------------------------------------------------------+
//| EA settings                                                      |
//+------------------------------------------------------------------+
input group "=== EA Settings ==="
input int  InpFirstMagicNumber       = 1000;
input int  InpArraySize              = 20;
input int  InpCyclesDistance         = 15;
input int  InpRandomDelayCandle      = 2;
input int  InpRandomDelaySeconds     = 2;
input int  InpRandomDelaytick        = 5;
input bool InpSaveToCsv              = true;

//+------------------------------------------------------------------+
//| Time filter settings                                             |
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
//| Trading settings                                                 |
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

int g_positionsDistancePoints = 0;

//+------------------------------------------------------------------+
//| Runtime state                                                    |
//+------------------------------------------------------------------+
CBoxTrader *g_boxTraders[];
CTimeFilter g_timeFilter;

int      g_completedBars       = 0;
datetime g_lastBarOpenTime     = 0;

bool     g_plantingPending      = false;
int      g_scheduledBarCount    = 0;

int      g_randomCandles        = 0;
int      g_randomSeconds        = 0;
int      g_randomTicks          = 0;

int      g_elapsedTicks         = 0;
datetime g_readyAfterTime       = 0;
int      g_readyAfterBarCount   = 0;

//+------------------------------------------------------------------+
//| Initialize a non-fixed random seed                               |
//+------------------------------------------------------------------+
void InitializeRandomSeed()
{
   ulong seed = GetMicrosecondCount();

   seed ^= (ulong)GetTickCount() << 16;
   seed ^= (ulong)TimeLocal();
   seed ^= (ulong)TimeCurrent();
   seed ^= (ulong)ChartID();

   MathSrand((int)(seed & 0x7FFFFFFF));

   // Discard initial values.
   for(int i = 0; i < 10; i++)
      MathRand();
}

//+------------------------------------------------------------------+
//| Return random integer in inclusive range [0, maximum]            |
//+------------------------------------------------------------------+
int RandomRange(const int maximum)
{
   if(maximum <= 0)
      return 0;

   return (int)MathRand() % (maximum + 1);
}

//+------------------------------------------------------------------+
//| Check whether a trader currently owns an open box                |
//+------------------------------------------------------------------+
bool IsTraderBusy(const int traderIndex)
{
   SBoxData currentBoxData;
   return g_boxTraders[traderIndex].GetBoxData(currentBoxData);
}

//+------------------------------------------------------------------+
//| Find first available instance and plant a box                    |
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
   }

   Print("CBoxTrader_ArrayEA: No available instance could plant a box this cycle.");
   return false;
}

//+------------------------------------------------------------------+
//| Schedule a new planting cycle                                    |
//+------------------------------------------------------------------+
void SchedulePlantingCycle()
{
   g_scheduledBarCount = g_completedBars;

   // Generate independent random delays for this cycle.
   g_randomCandles = RandomRange(InpRandomDelayCandle);
   g_randomSeconds = RandomRange(InpRandomDelaySeconds);
   g_randomTicks   = RandomRange(InpRandomDelaytick);

   g_readyAfterBarCount = g_scheduledBarCount + g_randomCandles;
   g_readyAfterTime = TimeCurrent() + g_randomSeconds;

   g_elapsedTicks = 0;
   g_plantingPending = true;

   Print("CBoxTrader_ArrayEA: Cycle scheduled. Random delays: candles=",
         g_randomCandles,
         ", seconds=", g_randomSeconds,
         ", ticks=", g_randomTicks);
}

//+------------------------------------------------------------------+
//| Detect new chart bars and schedule cycles                        |
//+------------------------------------------------------------------+
void CheckForNewBar()
{
   const datetime currentBarOpenTime = iTime(_Symbol, _Period, 0);

   if(currentBarOpenTime <= 0 || currentBarOpenTime == g_lastBarOpenTime)
      return;

   g_lastBarOpenTime = currentBarOpenTime;
   g_completedBars++;

   if(g_completedBars % InpCyclesDistance == 0)
   {
      // Do not replace an already pending cycle.
      if(!g_plantingPending)
         SchedulePlantingCycle();
   }
}

//+------------------------------------------------------------------+
//| Process scheduled planting                                       |
//+------------------------------------------------------------------+
void ProcessScheduledPlanting()
{
   if(!g_plantingPending)
      return;

   // Count ticks only after the cycle has been scheduled.
   g_elapsedTicks++;

   // Wait for the required number of completed candles.
   if(g_completedBars < g_readyAfterBarCount)
      return;

   // Wait for the required number of seconds.
   if(TimeCurrent() < g_readyAfterTime)
      return;

   // Wait for the required number of ticks.
   if(g_elapsedTicks <= g_randomTicks)
      return;

   // Keep the cycle pending until an allowed time is reached.
   if(!g_timeFilter.IsAllowed())
      return;

   // Consume this cycle.
   g_plantingPending = false;

   PlantBoxInFirstAvailableTrader();
}

//+------------------------------------------------------------------+
//| Expert initialization                                            |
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

   if(InpCyclesDistance <= 0 ||
      InpRandomDelayCandle < 0 ||
      InpRandomDelaySeconds < 0 ||
      InpRandomDelaySeconds > 86400 ||
      InpRandomDelaytick < 0)
   {
      Print("CBoxTrader_ArrayEA: Invalid cycle or random-delay settings.");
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

   InitializeRandomSeed();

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
         200,
         1,
         1,
         8,
         InpDrawLines,
         (InpDrawLines || InpSaveToCsv)
      );
   }

   g_lastBarOpenTime = iTime(_Symbol, _Period, 0);
   g_completedBars = 0;
   g_plantingPending = false;

   Print("CBoxTrader_ArrayEA initialized. Instances=", InpArraySize,
         ", symbol=", _Symbol,
         ", period=", EnumToString(_Period),
         ", distance=", g_positionsDistancePoints, " points.");

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Expert tick                                                      |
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
//| Expert deinitialization                                          |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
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
