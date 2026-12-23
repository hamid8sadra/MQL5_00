//+------------------------------------------------------------------+
//|                            CBoxTrader_ArrayEA_v04_class_v07.mq5   |
//| Creates and manages an array of independent CBoxTrader v7 boxes.  |
//| Every InpCyclesDistance completed bars a planting cycle is        |
//| scheduled with random candle / second / tick delays; the first    |
//| free instance of the array then plants one box.                   |
//+------------------------------------------------------------------+
#property strict
#property version   "4.00"
#property description "Array of independent CBoxTrader v7 boxes with time filter and random planting delays."

#include <BoxTrader\CBoxTrader_v07.mqh>
#include <CTimeFilter.mqh>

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
input group "=== CBoxTrader Drawing ==="
input int  InpBoxLevelsLength        = 30;
input int  InpBoxLevelsWidth         = 1;
input int  InpBoxBorderWidth         = 1;
input int  InpBoxFontSize            = 8;
input bool InpDrawLines              = false;
input bool InpShowHistory            = true;
input int  InpHistorySize            = 10;

//+------------------------------------------------------------------+
//| Trading settings                                                 |
//+------------------------------------------------------------------+
input group "=== Trading Settings ==="
input double InpLot                    = 0.1;

input int    InpNoisePoints            = 50;    // distance of the first order from PRICE_ZERO
input int    InpMovementPoints         = 100;   // span covered by the whole ladder
input int    InpNumberOfPositions      = 5;
input double InpPositionsDistanceSlope = 1.0;
input double InpLotSlope               = 1.0;
input EBoxLevelsMode InpLevelsMode     = MODE_0;

//+------------------------------------------------------------------+
//| Exit settings                                                    |
//+------------------------------------------------------------------+
input group "=== Exit Settings ==="
input EBoxExitMode InpExitMode        = EXIT_BY_BOUNDARY;
input double       InpBoxStopLost      = 10.0;
input double       InpBoxTargetProfit  = 10.0;

//+------------------------------------------------------------------+
//| Backtest performance                                             |
//+------------------------------------------------------------------+
input group "=== Backtest Performance ==="
//--- CBoxTrader v7 detects the Strategy Tester on its own and then skips
//--- state files and per-tick chart redraws. Turn this off to also skip the
//--- (bar-throttled) drawing in the visual tester.
input bool InpBacktestDraw            = true;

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
//| Check whether a trader currently owns a pending or placed box    |
//+------------------------------------------------------------------+
bool IsTraderBusy(const int traderIndex)
{
   if(traderIndex < 0 || traderIndex >= ArraySize(g_boxTraders))
      return true;

   if(CheckPointer(g_boxTraders[traderIndex]) == POINTER_INVALID)
      return true;

   SBoxData currentBoxData;

   //--- Slot 0 is the box waiting for its levels, slot 1 the placed box.
   if(g_boxTraders[traderIndex].GetBoxData(0, currentBoxData))
      return true;

   return g_boxTraders[traderIndex].GetBoxData(1, currentBoxData);
}

//+------------------------------------------------------------------+
//| Find first available instance and plant a box                    |
//+------------------------------------------------------------------+
bool PlantBoxInFirstAvailableTrader()
{
   for(int traderIndex = 0; traderIndex < ArraySize(g_boxTraders); traderIndex++)
   {
      if(IsTraderBusy(traderIndex))
         continue;

      if(g_boxTraders[traderIndex].PlantPositions())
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
   g_readyAfterTime     = TimeCurrent() + g_randomSeconds;

   g_elapsedTicks    = 0;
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

   if(InpLot <= 0.0 || InpNoisePoints <= 0 || InpMovementPoints <= 0 ||
      InpNumberOfPositions <= 0 ||
      InpPositionsDistanceSlope <= 0.0 || InpLotSlope <= 0.0)
   {
      Print("CBoxTrader_ArrayEA: Invalid trading settings.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(InpNoisePoints > 1073741823 || InpMovementPoints > 1073741823)
   {
      Print("CBoxTrader_ArrayEA: Noise or movement points are too large.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(InpHistorySize < 0 || InpBoxLevelsLength <= 0 ||
      InpBoxLevelsWidth <= 0 || InpBoxBorderWidth <= 0 || InpBoxFontSize <= 0)
   {
      Print("CBoxTrader_ArrayEA: Invalid drawing settings.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(InpExitMode == EXIT_BY_STOP_LOST && InpBoxStopLost <= 0.0)
   {
      Print("CBoxTrader_ArrayEA: EXIT_BY_STOP_LOST requires InpBoxStopLost > 0.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(InpExitMode == EXIT_BY_TARGET_PROFIT && InpBoxTargetProfit <= 0.0)
   {
      Print("CBoxTrader_ArrayEA: EXIT_BY_TARGET_PROFIT requires InpBoxTargetProfit > 0.");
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

   InitializeRandomSeed();

   if(ArrayResize(g_boxTraders, InpArraySize) != InpArraySize)
   {
      Print("CBoxTrader_ArrayEA: Failed to allocate trader array.");
      return INIT_FAILED;
   }

   int restoredBoxes = 0;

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
         InpBoxLevelsLength,
         InpBoxLevelsWidth,
         InpBoxBorderWidth,
         InpBoxFontSize,
         InpDrawLines,
         InpShowHistory,
         InpHistorySize,
         _Symbol,
         InpLot,
         "",
         "",
         InpNumberOfPositions,
         InpMovementPoints,
         InpNoisePoints,
         InpLevelsMode,
         InpPositionsDistanceSlope,
         InpLotSlope,
         InpExitMode,
         InpBoxStopLost,
         InpBoxTargetProfit
      );

      //--- Tester drawing is bar-throttled and visual-mode only. The input
      //--- lets a backtest drop the chart objects entirely.
      g_boxTraders[traderIndex].SetTesterDraw(
         InpBacktestDraw && (MQLInfoInteger(MQL_VISUAL_MODE) != 0));

      //--- Restores an open box after a timeframe / symbol / template change.
      if(g_boxTraders[traderIndex].RestoreState() &&
         IsTraderBusy(traderIndex))
      {
         restoredBoxes++;
      }
   }

   g_lastBarOpenTime = iTime(_Symbol, _Period, 0);
   g_completedBars   = 0;
   g_plantingPending = false;

   if(restoredBoxes > 0)
      Print("CBoxTrader_ArrayEA: Restored ", restoredBoxes, " active box(es).");

   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
      !MQLInfoInteger(MQL_TRADE_ALLOWED))
   {
      Print("CBoxTrader_ArrayEA: WARNING - Algo Trading is disabled. "
            "No box can be planted until it is enabled.");
   }

   Print("CBoxTrader_ArrayEA initialized. Instances=", InpArraySize,
         ", symbol=", _Symbol,
         ", period=", EnumToString(_Period),
         ", noise=", InpNoisePoints, " points",
         ", movement=", InpMovementPoints, " points",
         ", levels=", EnumToString(InpLevelsMode),
         ", exit=", EnumToString(InpExitMode),
         ", tester=", (MQLInfoInteger(MQL_TESTER) != 0),
         ", testerDraw=", InpBacktestDraw);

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
   for(int traderIndex = 0; traderIndex < ArraySize(g_boxTraders); traderIndex++)
   {
      if(CheckPointer(g_boxTraders[traderIndex]) == POINTER_INVALID)
         continue;

      //--- Keeps an open box on disk so OnInit() can restore it.
      g_boxTraders[traderIndex].FlushState(true);

      if(InpSaveToCsv && !g_boxTraders[traderIndex].SaveToCsv())
         Print("CBoxTrader_ArrayEA: CSV export failed for array index ",
               traderIndex, ", magic=", InpFirstMagicNumber + traderIndex);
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
