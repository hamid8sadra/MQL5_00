//+------------------------------------------------------------------+
//|                                        MassSpringMA_GridEA.mq5   |
//|                                  Copyright 2026, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#property strict
#property description "Trades the MassSpringMA colour buffer: one position, direction"
#property description "from the sign of the spring velocity. All indicator inputs are"
#property description "mirrored here, including the index grid, so the Strategy Tester"
#property description "optimizer can sweep the indicator parameters."

#include <Trade/Trade.mqh>

//+------------------------------------------------------------------+
//| Enums                                                            |
//|                                                                  |
//| The indicator enums live in MassSpringMA.mq5 and are not visible  |
//| here, so they are mirrored. The numeric values must stay          |
//| identical: iCustom() receives them as plain integers.             |
//+------------------------------------------------------------------+

enum ENUM_MSMA_SOURCE
{
   MSMA_SOURCE_TICK   = 0,   // Tick
   MSMA_SOURCE_CANDLE = 1    // Candle
};

enum ENUM_MSMA_TIMEFRAME
{
   MSMA_TIMEFRAME_M1    = 0,   // M1
   MSMA_TIMEFRAME_CHART = 1    // Chart
};

enum ENUM_MSMA_CANDLE_PRICE
{
   MSMA_CANDLE_PRICE_WICK       = 0,   // Wick
   MSMA_CANDLE_PRICE_THREEPOINT = 1    // ThreePoint
};

enum ENUM_MSMA_INPUT_MODE
{
   MSMA_INPUT_MASS_STIFFNESS_DAMPING      = 0,   // Mass-Stiffness-Damping
   MSMA_INPUT_WAVELENGTH_DAMPING_RATIO    = 1,   // Wavelength-DampingRatio
   MSMA_INPUT_NATURAL_FREQ_DAMPING_FACTOR = 2    // NaturalFreq-DampingFactor
};

//--- Value of the indicator colour buffer (buffer 1).
enum ENUM_MSMA_COLOR
{
   MSMA_COLOR_GRAY   = 0,   // Gray   (below the gray level)
   MSMA_COLOR_BLUE   = 1,   // Blue   (between gray level and gate)
   MSMA_COLOR_ORANGE = 2    // Orange (|velocity|^power >= gate)
};

//--- Allowed trade side. The values are the sign of the spring velocity.
enum ENUM_TRADE_SIDE
{
   TRADE_SIDE_SELL = -1,   // Sell only
   TRADE_SIDE_BOTH =  0,   // Both
   TRADE_SIDE_BUY  =  1    // Buy only
};

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+

input group "=== Signal ==="

//--- Only bars whose colour buffer equals this value are tradeable.
input ENUM_MSMA_COLOR InpTradeableColor = MSMA_COLOR_ORANGE;   // Tradeable area (colour buffer value)
input ENUM_TRADE_SIDE InpTradeSide      = TRADE_SIDE_BOTH;     // Allowed side (-1 sell, 0 both, 1 buy)
//--- Exit rule: a velocity sign against the open position closes it.
//--- The entry filter above does not gate the exit.
input bool            InpCloseOnFlip    = true;                // Close when the velocity sign flips

input group "=== Position ==="

input double InpLotSize          = 0.10;      // Volume (lots)
//--- 0 disables the stop. Without a stop the position is only closed by
//--- InpCloseOnFlip, so the loss is unbounded while the signal holds.
input int    InpStopLossPoints   = 500;       // Stop loss (points, 0 = none)
input int    InpTakeProfitPoints = 0;         // Take profit (points, 0 = none)
input ulong  InpMagic            = 20261226;  // Magic number
input int    InpSlippagePoints   = 20;        // Deviation (points)

input group "=== Optimization ==="

//--- OnTester() returns 0 below this trade count, so a pass with a few
//--- lucky trades cannot outrank a pass with a real sample.
input int    InpMinTradesForScore = 10;       // Minimum trades for a non-zero score

input group "=== Indicator: data source ==="

input ENUM_MSMA_SOURCE       InpIndSource      = MSMA_SOURCE_CANDLE;         // Source
input ENUM_MSMA_TIMEFRAME    InpIndTimeframe   = MSMA_TIMEFRAME_CHART;       // Timeframe
input ENUM_MSMA_CANDLE_PRICE InpIndCandlePrice = MSMA_CANDLE_PRICE_THREEPOINT; // Candle price

input group "=== Indicator: parameters ==="

input ENUM_MSMA_INPUT_MODE InpIndInputMode = MSMA_INPUT_NATURAL_FREQ_DAMPING_FACTOR; // Parameter mode
input double InpIndMass          = 1.0;          // Mass
input double InpIndStiffness     = 0.10;         // Stiffness
input double InpIndDamping       = 0.50;         // Damping
input double InpIndWavelength    = 3.16227766;   // Wavelength (bars)
input double InpIndDampingRatio  = 0.85;         // Damping ratio
input double InpIndNaturalFreq   = 0.31622777;   // Natural frequency omega [rad/bar]
input double InpIndDampingFactor = 0.85;         // Damping factor delta = zeta/zeta*
input double InpIndSpringPower   = 1.0;          // Spring power (1 = linear)
input double InpIndVelocityThreshold   = 0.075;  // Velocity threshold on |v|^power
input double InpIndVelocityGrayPercent = 50.0;   // Gray threshold (% of threshold)
input double InpIndVelocityPower       = 1.0;    // Velocity power for threshold mapping

input group "=== Indicator: grid search ==="

//--- Mirror of the indicator grid inputs. The defaults below match the
//--- plain inputs above, so InpIndGridSearch can be toggled without
//--- changing the result. Give an optimizer range to the indexes you want
//--- to sweep; -1 keeps the plain input value.
input bool   InpIndGridSearch         = true;   // Use the indicator index grid
input int    InpIndGridInputMode      = 2;      // Parameter mode index
input int    InpIndGridCandlePrice    = 1;      // Candle price index
input int    InpIndGridMass           = 1;      // Mass index
input int    InpIndGridStiffness      = 5;      // Stiffness index
input int    InpIndGridDamping        = 3;      // Damping index
input int    InpIndGridWavelength     = 3;      // Wavelength index
input int    InpIndGridDampingRatio   = 3;      // Damping ratio index
input int    InpIndGridNaturalFreq    = 7;      // Natural frequency index
input int    InpIndGridDampingFactor  = 3;      // Damping factor index
input int    InpIndGridSpringPower    = 0;      // Spring power index
input int    InpIndGridVelGate        = 7;      // Velocity gate index (price/bar)
input int    InpIndGridVelGrayPercent = 3;      // Velocity gray percent index
input bool   InpIndAutoGateScale     = true;   // Derive the gate scale from the symbol ATR
input double InpIndGridVelGateScale   = 1.0;    // Velocity gate scale (manual, used when auto is off)

//+------------------------------------------------------------------+
//| Constants                                                        |
//+------------------------------------------------------------------+

//--- Indicator location relative to MQL5\Indicators, without extension.
#define INDICATOR_PATH          "MassSpringMA\\MassSpringMA"

//--- Buffer indexes of MassSpringMA.
#define INDICATOR_SPRING_BUFFER 0   // spring value
#define INDICATOR_COLOR_BUFFER  1   // colour index

//--- ENUM_MASS_SPRING_MODE: 0 = fixed, no keyboard and no chart comment.
#define INDICATOR_MODE_FIXED    0

//--- Signals are read from the last closed bar only, so a forming bar
//--- cannot repaint an entry.
#define SIGNAL_SHIFT            1
#define SIGNAL_BARS             (SIGNAL_SHIFT + 2)

#define TRADE_COMMENT           "MSMA"

//--- Gate table slot that maps to one average bar range when
//--- InpIndAutoGateScale is on. Slot 7 of GRID_VEL_GATE is 0.075.
#define GATE_REFERENCE          0.075
#define GATE_SCALE_BARS         200

//+------------------------------------------------------------------+
//| Globals                                                          |
//+------------------------------------------------------------------+

CTrade   g_trade;
int      g_indicator      = INVALID_HANDLE;
datetime g_last_bar_time  = 0;

double   g_volume_min     = 0.0;
double   g_volume_max     = 0.0;
double   g_volume_step    = 0.0;
int      g_volume_digits  = 2;
int      g_stops_level    = 0;
double   g_gate_scale     = 1.0;

//+------------------------------------------------------------------+
//| Initialization                                                   |
//+------------------------------------------------------------------+

int OnInit()
{
   if(InpLotSize <= 0.0)
   {
      Print("MassSpringMA_GridEA: InpLotSize must be positive");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(!IsTradingAllowed())
      return INIT_FAILED;

   g_volume_min  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   g_volume_max  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   g_volume_step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   g_stops_level = (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);

   if(g_volume_step <= 0.0 || g_volume_min <= 0.0)
   {
      Print("MassSpringMA_GridEA: invalid volume limits for ", _Symbol);
      return INIT_FAILED;
   }

   g_volume_digits = VolumeDigits(g_volume_step);

   g_trade.SetExpertMagicNumber(InpMagic);
   g_trade.SetDeviationInPoints((ulong)MathMax(0, InpSlippagePoints));
   g_trade.SetTypeFillingBySymbol(_Symbol);
   g_trade.SetAsyncMode(false);
   g_trade.LogLevel(LOG_LEVEL_ERRORS);

   g_gate_scale = InpIndAutoGateScale ? AutoGateScale() : InpIndGridVelGateScale;

   g_indicator = CreateIndicator();

   if(g_indicator == INVALID_HANDLE)
      return INIT_FAILED;

   g_last_bar_time = 0;

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Deinitialization                                                 |
//+------------------------------------------------------------------+

void OnDeinit(const int reason)
{
   if(g_indicator != INVALID_HANDLE)
   {
      IndicatorRelease(g_indicator);
      g_indicator = INVALID_HANDLE;
   }
}

//+------------------------------------------------------------------+
//| Tick                                                             |
//+------------------------------------------------------------------+

void OnTick()
{
   //--- Bar based: one evaluation per completed bar.
   if(!IsNewBar())
      return;

   if(BarsCalculated(g_indicator) < SIGNAL_BARS)
      return;

   int color_index = -1;
   int side        = 0;

   if(!ReadSignal(color_index, side))
      return;

   int position_type = -1;
   bool has_position = FindOwnPosition(position_type);

   //--- Exit first: the flip rule does not depend on the entry filter.
   if(has_position && InpCloseOnFlip)
   {
      int position_side = (position_type == POSITION_TYPE_BUY) ? 1 : -1;

      if(side != position_side)
      {
         if(!CloseOwnPositions())
            return;

         has_position = false;
      }
   }

   //--- One position at a time.
   if(has_position)
      return;

   if(color_index != (int)InpTradeableColor)
      return;

   if(InpTradeSide != TRADE_SIDE_BOTH && side != (int)InpTradeSide)
      return;

   OpenPosition(side);
}

//+------------------------------------------------------------------+
//| Indicator handle                                                 |
//|                                                                  |
//| The parameter order must match the input order of MassSpringMA.   |
//| InpMode is forced to fixed and InpAutoLoadPreset to false: a      |
//| preset would silently replace the grid point being tested.        |
//+------------------------------------------------------------------+

int CreateIndicator()
{
   int handle = iCustom(
      _Symbol,
      PERIOD_CURRENT,
      INDICATOR_PATH,
      (int)InpIndSource,
      (int)InpIndTimeframe,
      (int)InpIndCandlePrice,
      INDICATOR_MODE_FIXED,
      (int)InpIndInputMode,
      false,
      InpIndMass,
      InpIndStiffness,
      InpIndDamping,
      InpIndWavelength,
      InpIndDampingRatio,
      InpIndNaturalFreq,
      InpIndDampingFactor,
      InpIndSpringPower,
      InpIndVelocityThreshold,
      InpIndVelocityGrayPercent,
      InpIndVelocityPower,
      InpIndGridSearch,
      InpIndGridInputMode,
      InpIndGridCandlePrice,
      InpIndGridMass,
      InpIndGridStiffness,
      InpIndGridDamping,
      InpIndGridWavelength,
      InpIndGridDampingRatio,
      InpIndGridNaturalFreq,
      InpIndGridDampingFactor,
      InpIndGridSpringPower,
      InpIndGridVelGate,
      InpIndGridVelGrayPercent,
      g_gate_scale,
      2,        // InpWidth
      false     // InpExportCsv: one file per optimizer pass would be noise
   );

   if(handle == INVALID_HANDLE)
      Print("MassSpringMA_GridEA: cannot create ", INDICATOR_PATH,
            " handle, error=", GetLastError());

   return handle;
}

//+------------------------------------------------------------------+
//| New bar guard                                                    |
//+------------------------------------------------------------------+

bool IsNewBar()
{
   datetime current = iTime(_Symbol, PERIOD_CURRENT, 0);

   if(current == 0 || current == g_last_bar_time)
      return false;

   g_last_bar_time = current;

   return true;
}

//+------------------------------------------------------------------+
//| Signal                                                           |
//|                                                                  |
//| colour : colour buffer of the last closed bar.                   |
//| side   : sign of the spring velocity on the same bar.            |
//|                                                                  |
//| The indicator integrates position += velocity * dt with dt = 1   |
//| per completed bar, so the spring difference of two consecutive   |
//| bars is exactly the velocity. Velocity is not exported as a      |
//| buffer, this difference is the only way to read its sign.        |
//+------------------------------------------------------------------+

bool ReadSignal(int &color_index, int &side)
{
   double spring[];
   double colors[];

   ArraySetAsSeries(spring, true);
   ArraySetAsSeries(colors, true);

   if(CopyBuffer(g_indicator, INDICATOR_SPRING_BUFFER, 0, SIGNAL_BARS, spring) < SIGNAL_BARS)
      return false;

   if(CopyBuffer(g_indicator, INDICATOR_COLOR_BUFFER, 0, SIGNAL_BARS, colors) < SIGNAL_BARS)
      return false;

   if(spring[SIGNAL_SHIFT] == EMPTY_VALUE || spring[SIGNAL_SHIFT + 1] == EMPTY_VALUE)
      return false;

   if(!MathIsValidNumber(spring[SIGNAL_SHIFT]) || !MathIsValidNumber(spring[SIGNAL_SHIFT + 1]))
      return false;

   double velocity = spring[SIGNAL_SHIFT] - spring[SIGNAL_SHIFT + 1];

   color_index = (int)MathRound(colors[SIGNAL_SHIFT]);

   if(velocity > 0.0)
      side = 1;
   else if(velocity < 0.0)
      side = -1;
   else
      side = 0;

   return (side != 0);
}

//+------------------------------------------------------------------+
//| Position lookup (symbol + magic)                                 |
//+------------------------------------------------------------------+

bool FindOwnPosition(int &position_type)
{
   position_type = -1;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0)
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if((ulong)PositionGetInteger(POSITION_MAGIC) != InpMagic)
         continue;

      position_type = (int)PositionGetInteger(POSITION_TYPE);

      return true;
   }

   return false;
}

//+------------------------------------------------------------------+
//| Close every position of this EA on this symbol                   |
//+------------------------------------------------------------------+

bool CloseOwnPositions()
{
   bool all_closed = true;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0)
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if((ulong)PositionGetInteger(POSITION_MAGIC) != InpMagic)
         continue;

      if(!g_trade.PositionClose(ticket, (ulong)MathMax(0, InpSlippagePoints)))
      {
         Print("MassSpringMA_GridEA: close failed, ticket=", ticket,
               " retcode=", g_trade.ResultRetcode(),
               " (", g_trade.ResultRetcodeDescription(), ")");

         all_closed = false;
      }
   }

   return all_closed;
}

//+------------------------------------------------------------------+
//| Open one market position in the given direction                  |
//+------------------------------------------------------------------+

bool OpenPosition(const int side)
{
   if(side == 0)
      return false;

   double volume = NormalizeVolume(InpLotSize);

   if(volume <= 0.0)
   {
      Print("MassSpringMA_GridEA: volume ", DoubleToString(InpLotSize, 2),
            " is outside the symbol limits");
      return false;
   }

   double price = (side > 0) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
                             : SymbolInfoDouble(_Symbol, SYMBOL_BID);

   if(price <= 0.0)
      return false;

   double stop_distance   = StopDistance(InpStopLossPoints);
   double profit_distance = StopDistance(InpTakeProfitPoints);

   double sl = 0.0;
   double tp = 0.0;

   if(stop_distance > 0.0)
      sl = NormalizePrice(price - side * stop_distance);

   if(profit_distance > 0.0)
      tp = NormalizePrice(price + side * profit_distance);

   bool sent = (side > 0)
               ? g_trade.Buy(volume, _Symbol, 0.0, sl, tp, TRADE_COMMENT)
               : g_trade.Sell(volume, _Symbol, 0.0, sl, tp, TRADE_COMMENT);

   if(!sent)
   {
      Print("MassSpringMA_GridEA: ", (side > 0 ? "buy" : "sell"),
            " failed, retcode=", g_trade.ResultRetcode(),
            " (", g_trade.ResultRetcodeDescription(), ")");
      return false;
   }

   return true;
}

//+------------------------------------------------------------------+
//| Distance in price for a stop in points                           |
//|                                                                  |
//| A value below the broker minimum is raised to the minimum, so a   |
//| too tight input cannot produce an invalid request.                |
//+------------------------------------------------------------------+

double StopDistance(const int points)
{
   if(points <= 0)
      return 0.0;

   int minimum   = g_stops_level + 1;
   int effective = (points < minimum) ? minimum : points;

   return effective * _Point;
}

//+------------------------------------------------------------------+
//| Volume helpers                                                   |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Gate scale derived from the symbol's own volatility              |
//|                                                                  |
//| The indicator gate table is in price/bar and was calibrated on a  |
//| 3-digit FX pair, so the same index means a different thing on     |
//| EURUSD and on XAUUSD. Scaling by the average bar range makes one  |
//| table valid on every symbol: the reference slot becomes exactly   |
//| one average bar range, so gate index 7 = 1 ATR/bar.               |
//+------------------------------------------------------------------+

double AutoGateScale()
{
   MqlRates rates[];

   int copied = CopyRates(_Symbol, PERIOD_CURRENT, 0, GATE_SCALE_BARS, rates);

   if(copied < 20)
      return InpIndGridVelGateScale;

   double sum = 0.0;

   for(int i = 0; i < copied; i++)
      sum += rates[i].high - rates[i].low;

   double average_range = sum / (double)copied;

   if(average_range <= 0.0)
      return InpIndGridVelGateScale;

   return average_range / GATE_REFERENCE;
}

double NormalizeVolume(const double volume)
{
   if(g_volume_step <= 0.0)
      return 0.0;

   double steps  = MathRound(volume / g_volume_step);
   double result = NormalizeDouble(steps * g_volume_step, g_volume_digits);

   if(result < g_volume_min)
      result = g_volume_min;

   if(result > g_volume_max)
      result = g_volume_max;

   return result;
}

//--- Number of decimals of the volume step (0.01 -> 2, 0.001 -> 3).
int VolumeDigits(const double step)
{
   for(int digits = 0; digits <= 8; digits++)
   {
      double scaled = step * MathPow(10.0, digits);

      if(MathAbs(scaled - MathRound(scaled)) < 1e-9)
         return digits;
   }

   return 8;
}

//+------------------------------------------------------------------+
//| Price snapped to the tick size                                   |
//+------------------------------------------------------------------+

double NormalizePrice(const double price)
{
   double tick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);

   if(tick <= 0.0)
      return NormalizeDouble(price, _Digits);

   return NormalizeDouble(MathRound(price / tick) * tick, _Digits);
}

//+------------------------------------------------------------------+
//| Trading permissions of terminal, program, account and symbol     |
//+------------------------------------------------------------------+

bool IsTradingAllowed()
{
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
   {
      Print("MassSpringMA_GridEA: trading is disabled in the terminal");
      return false;
   }

   if(!MQLInfoInteger(MQL_TRADE_ALLOWED))
   {
      Print("MassSpringMA_GridEA: trading is disabled for this program");
      return false;
   }

   if(!AccountInfoInteger(ACCOUNT_TRADE_EXPERT))
   {
      Print("MassSpringMA_GridEA: expert trading is disabled on the account");
      return false;
   }

   long trade_mode = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_MODE);

   if(trade_mode == SYMBOL_TRADE_MODE_DISABLED || trade_mode == SYMBOL_TRADE_MODE_CLOSEONLY)
   {
      Print("MassSpringMA_GridEA: symbol ", _Symbol, " does not accept new positions");
      return false;
   }

   return true;
}
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Custom optimization criterion                                    |
//|                                                                  |
//| Recovery factor scaled by a trade count confidence: a pass with   |
//| three lucky trades must not outrank a pass with sixty. Returns 0  |
//| below InpMinTradesForScore, which pushes thin samples to the      |
//| bottom of the optimization table.                                 |
//|                                                                  |
//| Used only when the tester criterion is "Custom max". The report   |
//| is ranked again offline anyway, this is a convenience.            |
//+------------------------------------------------------------------+

double OnTester()
{
   double trades = TesterStatistics(STAT_TRADES);

   if(trades < (double)InpMinTradesForScore)
      return 0.0;

   double profit = TesterStatistics(STAT_PROFIT);
   double dd     = TesterStatistics(STAT_EQUITY_DD);

   //--- A pass without drawdown would divide by zero; fall back to 1%
   //--- of the initial deposit so the ratio stays finite.
   if(dd <= 0.0)
      dd = TesterStatistics(STAT_INITIAL_DEPOSIT) * 0.01;

   if(dd <= 0.0)
      return 0.0;

   double recovery   = profit / dd;
   double confidence = MathSqrt(trades / (double)InpMinTradesForScore);

   return recovery * confidence;
}
//+------------------------------------------------------------------+
