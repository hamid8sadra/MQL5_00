//+------------------------------------------------------------------+
//| WeightedPriceEA_MultiPosition_Spaced.mq5                         |
//| Normal / BackTest / Optimazer modes                              |
//+------------------------------------------------------------------+
#property strict

#include <Trade/Trade.mqh>
CTrade trade;

enum PositionType { BUY, SELL };
enum Inp_Mode { Normal, BackTest, Optimazer };

input Inp_Mode      inp_mode = Normal;
input PositionType  position_type = BUY;
input double        lot_size = 0.01;
input int           max_positions = 1;
input int           period_base = 60;
input int           period_step = 0;
input int           upper_quantile = 95;
input int           lower_quantile = 5;
input bool          use_1M_candles = true;
input bool          show_q50 = true;
input bool          show_q95 = true;
input bool          show_q05 = true;
input bool          show_mode = true;
input int           histogram_bins = 100;

// Minimum price distance between entries.
input int           Price_step = -2;

// Open conditions: 1 => left > right, -1 => left < right, 0 => ignored.
input int O01 = 0; // Open Mode vs Q50
input int O02 = 0; // Open Mode vs Q95
input int O03 = 0; // Open Mode vs Q05
input int O04 = 0; // Open Price vs Mode
input int O05 = 0; // Open Price vs Q05
input int O06 = 0; // Open Price vs Q50
input int O07 = 0; // Open Price vs Q95

input int C01 = 0; // Close Mode vs Q50
input int C02 = 0; // Close Mode vs Q95
input int C03 = 0; // Close Mode vs Q05
input int C04 = 0; // Close Price vs Mode
input int C05 = 0; // Close Price vs Q05
input int C06 = 0; // Close Price vs Q50
input int C07 = 0; // Close Price vs Q95

input bool  debug_mode = false;
input ulong magic_number = 2601001;

string INDICATOR_NAME = "AdaptiveTrader\\WeightedPricePDF";

int      g_indicator_handle = INVALID_HANDLE;
datetime g_last_bar_time = 0;
int      g_actual_period = 0;
int      g_open_count = 0;
int      g_close_count = 0;

double   g_last_q50 = 0.0;
double   g_last_q95 = 0.0;
double   g_last_q05 = 0.0;
double   g_last_mode = 0.0;

bool     g_previous_open_condition = false;
double   g_current_bid = 0.0;
double   g_current_ask = 0.0;

int      g_data_file = INVALID_HANDLE;
string   g_data_filename = "";

// Entry-price range recorded since this EA instance started.
double   g_last_max_entry_price = 0.0;
double   g_last_min_entry_price = 0.0;
bool     g_has_entry_price = false;

struct IndicatorRecord
{
   datetime time;
   double q50;
   double q95;
   double q05;
   double mode;
   double bid;
   double ask;
};

IndicatorRecord g_records[];
int g_record_count = 0;

//+------------------------------------------------------------------+
//| Debug output                                                     |
//+------------------------------------------------------------------+
void DebugPrint(const string text)
{
   if(debug_mode)
      Print("[WeightedPriceEA_MultiPosition_Spaced] ", text);
}

//+------------------------------------------------------------------+
//| Calculate the actual indicator period                            |
//+------------------------------------------------------------------+
int CalculateActualPeriod()
{
   int period = (int)((double)period_base * MathPow(1.6, period_step));
   return (period < 1 ? 1 : period);
}

//+------------------------------------------------------------------+
//| Shared data filename                                             |
//+------------------------------------------------------------------+
string BuildDataFilename()
{
   return StringFormat(
      "AdaptiveTrader\\Ad_%d_%d_%d_%d.csv",
      period_base,
      period_step,
      upper_quantile,
      lower_quantile
   );
}

//+------------------------------------------------------------------+
//| Create indicator                                                 |
//+------------------------------------------------------------------+
bool CreateIndicator()
{
   g_actual_period = CalculateActualPeriod();

   g_indicator_handle = iCustom(
      _Symbol,
      _Period,
      INDICATOR_NAME,
      g_actual_period,
      upper_quantile,
      lower_quantile,
      use_1M_candles,
      show_q50,
      show_q95,
      show_q05,
      show_mode,
      histogram_bins,
      debug_mode
   );

   if(g_indicator_handle == INVALID_HANDLE)
   {
      Print(
         "[WeightedPriceEA_MultiPosition_Spaced] ERROR: Cannot create indicator. Name=",
         INDICATOR_NAME,
         " Error=",
         GetLastError()
      );
      return false;
   }

   DebugPrint(
      StringFormat(
         "Indicator created. period=%d period_step=%d",
         g_actual_period,
         period_step
      )
   );

   return true;
}

//+------------------------------------------------------------------+
//| Read indicator values from the previous closed bar              |
//+------------------------------------------------------------------+
bool GetIndicatorValues(
   double &q50,
   double &q95,
   double &q05,
   double &mode
)
{
   if(g_indicator_handle == INVALID_HANDLE)
      return false;

   double b50[1], b95[1], b05[1], bm[1];

   if(CopyBuffer(g_indicator_handle, 0, 1, 1, b50) != 1)
      return false;

   if(CopyBuffer(g_indicator_handle, 1, 1, 1, b95) != 1)
      return false;

   if(CopyBuffer(g_indicator_handle, 2, 1, 1, b05) != 1)
      return false;

   if(CopyBuffer(g_indicator_handle, 3, 1, 1, bm) != 1)
      return false;

   q50 = b50[0];
   q95 = b95[0];
   q05 = b05[0];
   mode = bm[0];

   if(q50 == EMPTY_VALUE ||
      q95 == EMPTY_VALUE ||
      q05 == EMPTY_VALUE ||
      mode == EMPTY_VALUE)
   {
      return false;
   }

   return true;
}

//+------------------------------------------------------------------+
//| Compare values                                                   |
//+------------------------------------------------------------------+
bool CompareValues(
   const double left,
   const double right,
   const int relation
)
{
   if(relation == 0)
      return true;

   if(relation > 0)
      return left > right;

   if(relation < 0)
      return left < right;

   return false;
}

//+------------------------------------------------------------------+
//| Compare current market price                                     |
//+------------------------------------------------------------------+
bool ComparePrice(const double level, const int relation)
{
   if(relation == 0)
      return true;

   if(relation > 0)
      return g_current_bid > level;

   if(relation < 0)
      return g_current_ask < level;

   return false;
}

//+------------------------------------------------------------------+
//| Existing open conditions                                         |
//+------------------------------------------------------------------+
bool EvaluateOpenConditions(
   const double q50,
   const double q95,
   const double q05,
   const double mode
)
{
   return CompareValues(mode, q50, O01) &&
          CompareValues(mode, q95, O02) &&
          CompareValues(mode, q05, O03) &&
          ComparePrice(mode, O04) &&
          ComparePrice(q05, O05) &&
          ComparePrice(q50, O06) &&
          ComparePrice(q95, O07);
}

//+------------------------------------------------------------------+
//| Existing close conditions                                        |
//+------------------------------------------------------------------+
bool EvaluateCloseConditions(
   const double q50,
   const double q95,
   const double q05,
   const double mode
)
{
   return CompareValues(mode, q50, C01) &&
          CompareValues(mode, q95, C02) &&
          CompareValues(mode, q05, C03) &&
          ComparePrice(mode, C04) &&
          ComparePrice(q05, C05) &&
          ComparePrice(q50, C06) &&
          ComparePrice(q95, C07);
}

//+------------------------------------------------------------------+
//| Check whether any open condition is enabled                      |
//+------------------------------------------------------------------+
bool HasOpenCondition()
{
   return O01 != 0 || O02 != 0 || O03 != 0 ||
          O04 != 0 || O05 != 0 || O06 != 0 || O07 != 0;
}

//+------------------------------------------------------------------+
//| Check whether any close condition is enabled                     |
//+------------------------------------------------------------------+
bool HasCloseCondition()
{
   return C01 != 0 || C02 != 0 || C03 != 0 ||
          C04 != 0 || C05 != 0 || C06 != 0 || C07 != 0;
}

//+------------------------------------------------------------------+
//| Count managed positions                                          |
//+------------------------------------------------------------------+
int CountManagedPositions()
{
   int count = 0;

   for(int i = PositionsTotal() - 1; i >= 0; --i)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if((ulong)PositionGetInteger(POSITION_MAGIC) != magic_number)
         continue;

      ++count;
   }

   return count;
}

//+------------------------------------------------------------------+
//| Update entry-price extremes after a successful trade             |
//+------------------------------------------------------------------+
void RegisterEntryPrice(const double entry_price)
{
   if(entry_price <= 0.0)
      return;

   if(!g_has_entry_price)
   {
      g_last_max_entry_price = entry_price;
      g_last_min_entry_price = entry_price;
      g_has_entry_price = true;
   }
   else
   {
      if(entry_price > g_last_max_entry_price)
         g_last_max_entry_price = entry_price;

      if(entry_price < g_last_min_entry_price)
         g_last_min_entry_price = entry_price;
   }

   DebugPrint(
      StringFormat(
         "ENTRY RANGE UPDATED | price=%.5f | min=%.5f | max=%.5f",
         entry_price,
         g_last_min_entry_price,
         g_last_max_entry_price
      )
   );
}

//+------------------------------------------------------------------+
//| Calculate the minimum distance for a new entry                   |
//+------------------------------------------------------------------+
double CalculateMinPriceMove(const double q50)
{
   return q50 * MathPow(1.6, Price_step) / 100.0;
}

//+------------------------------------------------------------------+
//| Final entry-distance filter                                      |
//| BUY uses Ask; SELL uses Bid.                                     |
//+------------------------------------------------------------------+
bool CanOpenAtCurrentPrice(const double q50)
{
   // The first trade is not restricted by the entry-distance filter.
   if(!g_has_entry_price)
      return true;

   double min_price_move = CalculateMinPriceMove(q50);

   if(min_price_move <= 0.0)
   {
      DebugPrint(
         StringFormat(
            "ENTRY BLOCKED | invalid min_price_move=%.8f | Q50=%.5f",
            min_price_move,
            q50
         )
      );
      return false;
   }

   double candidate_price =
      (position_type == BUY) ? g_current_ask : g_current_bid;

   bool outside_upper =
      candidate_price > g_last_max_entry_price + min_price_move;

   bool outside_lower =
      candidate_price < g_last_min_entry_price - min_price_move;

   bool allowed = outside_upper || outside_lower;

   if(!allowed)
   {
      DebugPrint(
         StringFormat(
            "ENTRY BLOCKED BY DISTANCE | type=%s | price=%.5f | "
            "min=%.5f | max=%.5f | required_distance=%.5f",
            EnumToString(position_type),
            candidate_price,
            g_last_min_entry_price,
            g_last_max_entry_price,
            min_price_move
         )
      );
   }
   else
   {
      DebugPrint(
         StringFormat(
            "ENTRY DISTANCE PASSED | type=%s | price=%.5f | "
            "min=%.5f | max=%.5f | required_distance=%.5f",
            EnumToString(position_type),
            candidate_price,
            g_last_min_entry_price,
            g_last_max_entry_price,
            min_price_move
         )
      );
   }

   return allowed;
}

//+------------------------------------------------------------------+
//| Open BUY                                                         |
//+------------------------------------------------------------------+
bool OpenBuy()
{
   trade.SetExpertMagicNumber(magic_number);

   bool result = trade.Buy(
      lot_size,
      _Symbol,
      0.0,
      0.0,
      0.0,
      "WeightedPriceEA_MultiPosition_Spaced"
   );

   if(result)
   {
      ++g_open_count;

      double entry_price = trade.ResultPrice();
      if(entry_price <= 0.0)
         entry_price = g_current_ask;

      RegisterEntryPrice(entry_price);

      DebugPrint(
         StringFormat(
            "OPEN BUY | lot=%.2f | price=%.5f | positions=%d/%d",
            lot_size,
            entry_price,
            CountManagedPositions(),
            max_positions
         )
      );
   }
   else
   {
      DebugPrint(
         StringFormat(
            "OPEN BUY FAILED | retcode=%u | %s",
            trade.ResultRetcode(),
            trade.ResultRetcodeDescription()
         )
      );
   }

   return result;
}

//+------------------------------------------------------------------+
//| Open SELL                                                        |
//+------------------------------------------------------------------+
bool OpenSell()
{
   trade.SetExpertMagicNumber(magic_number);

   bool result = trade.Sell(
      lot_size,
      _Symbol,
      0.0,
      0.0,
      0.0,
      "WeightedPriceEA_MultiPosition_Spaced"
   );

   if(result)
   {
      ++g_open_count;

      double entry_price = trade.ResultPrice();
      if(entry_price <= 0.0)
         entry_price = g_current_bid;

      RegisterEntryPrice(entry_price);

      DebugPrint(
         StringFormat(
            "OPEN SELL | lot=%.2f | price=%.5f | positions=%d/%d",
            lot_size,
            entry_price,
            CountManagedPositions(),
            max_positions
         )
      );
   }
   else
   {
      DebugPrint(
         StringFormat(
            "OPEN SELL FAILED | retcode=%u | %s",
            trade.ResultRetcode(),
            trade.ResultRetcodeDescription()
         )
      );
   }

   return result;
}

//+------------------------------------------------------------------+
//| Open position according to configured direction                  |
//+------------------------------------------------------------------+
bool OpenPosition()
{
   if(position_type == BUY)
      return OpenBuy();

   if(position_type == SELL)
      return OpenSell();

   return false;
}

//+------------------------------------------------------------------+
//| Close all managed positions                                      |
//+------------------------------------------------------------------+
void CloseAllPositions()
{
   trade.SetExpertMagicNumber(magic_number);

   for(int i = PositionsTotal() - 1; i >= 0; --i)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if((ulong)PositionGetInteger(POSITION_MAGIC) != magic_number)
         continue;

      if(trade.PositionClose(ticket))
      {
         ++g_close_count;

         DebugPrint(
            StringFormat(
               "CLOSE SUCCESS | ticket=%I64u | price=%.5f",
               ticket,
               g_current_bid
            )
         );
      }
      else
      {
         DebugPrint(
            StringFormat(
               "CLOSE FAILED | ticket=%I64u | retcode=%u | %s",
               ticket,
               trade.ResultRetcode(),
               trade.ResultRetcodeDescription()
            )
         );
      }
   }

   DebugPrint(
      StringFormat(
         "CLOSE ALL FINISHED | remaining_positions=%d",
         CountManagedPositions()
      )
   );
   if(CountManagedPositions() == 0)
   {
      g_last_max_entry_price = 0.0;
      g_last_min_entry_price = 0.0;
      g_has_entry_price = false;
   }
}

//+------------------------------------------------------------------+
//| Create CSV for BackTest mode                                     |
//+------------------------------------------------------------------+
bool OpenBackTestDataFile()
{
   // FILE_COMMON makes the same file visible to separate tester agents.
   if(!FolderCreate("AdaptiveTrader", FILE_COMMON) &&
      GetLastError() != 5019)
   {
      DebugPrint(
         StringFormat(
            "FolderCreate notice/error=%d (folder may already exist)",
            GetLastError()
         )
      );
   }

   g_data_filename = BuildDataFilename();

   g_data_file = FileOpen(
      g_data_filename,
      FILE_WRITE | FILE_CSV | FILE_COMMON |
      FILE_SHARE_READ | FILE_SHARE_WRITE,
      ','
   );

   if(g_data_file == INVALID_HANDLE)
   {
      Print(
         "[WeightedPriceEA_MultiPosition_Spaced] ERROR: Cannot create data file ",
         g_data_filename,
         " Error=",
         GetLastError()
      );
      return false;
   }

   FileWrite(
      g_data_file,
      "time", "q50", "q95", "q05", "mode", "bid", "ask"
   );

   FileFlush(g_data_file);
   return true;
}

//+------------------------------------------------------------------+
//| Write one BackTest data record                                   |
//+------------------------------------------------------------------+
bool WriteBackTestRecord(
   const datetime bar_time,
   const double q50,
   const double q95,
   const double q05,
   const double mode,
   const double bid,
   const double ask
)
{
   if(g_data_file == INVALID_HANDLE)
      return false;

   uint written = FileWrite(
      g_data_file,
      (long)bar_time,
      q50,
      q95,
      q05,
      mode,
      bid,
      ask
   );

   FileFlush(g_data_file);
   return (written > 0);
}

//+------------------------------------------------------------------+
//| Load shared CSV for Optimazer mode                               |
//+------------------------------------------------------------------+
bool LoadOptimizerData()
{
   g_data_filename = BuildDataFilename();

   while(!IsStopped())
   {
      ResetLastError();

      int handle = FileOpen(
         g_data_filename,
         FILE_READ | FILE_CSV | FILE_COMMON |
         FILE_SHARE_READ | FILE_SHARE_WRITE,
         ','
      );

      if(handle == INVALID_HANDLE)
      {
         Print(
            "[WeightedPriceEA_MultiPosition_Spaced] Waiting for data file: ",
            g_data_filename,
            " Error=",
            GetLastError()
         );

         Sleep(250);
         continue;
      }

      // Skip CSV header.
      for(int k = 0; k < 7 && !FileIsEnding(handle); ++k)
         FileReadString(handle);

      ArrayResize(g_records, 0);
      g_record_count = 0;

      bool malformed = false;

      while(!FileIsEnding(handle))
      {
         string time_text = FileReadString(handle);
         if(time_text == "" && FileIsEnding(handle))
            break;

         string s_q50 = FileReadString(handle);
         string s_q95 = FileReadString(handle);
         string s_q05 = FileReadString(handle);
         string s_mode = FileReadString(handle);
         string s_bid = FileReadString(handle);
         string s_ask = FileReadString(handle);

         if(time_text == "" ||
            s_q50 == "" ||
            s_q95 == "" ||
            s_q05 == "" ||
            s_mode == "" ||
            s_bid == "" ||
            s_ask == "")
         {
            malformed = true;
            break;
         }

         int n = g_record_count;

         if(ArrayResize(g_records, n + 1, 4096) != n + 1)
         {
            malformed = true;
            break;
         }

         g_records[n].time = (datetime)StringToInteger(time_text);
         g_records[n].q50 = StringToDouble(s_q50);
         g_records[n].q95 = StringToDouble(s_q95);
         g_records[n].q05 = StringToDouble(s_q05);
         g_records[n].mode = StringToDouble(s_mode);
         g_records[n].bid = StringToDouble(s_bid);
         g_records[n].ask = StringToDouble(s_ask);

         ++g_record_count;
      }

      FileClose(handle);

      if(!malformed && g_record_count > 0)
      {
         DebugPrint(
            StringFormat(
               "Loaded %d records from %s",
               g_record_count,
               g_data_filename
            )
         );

         return true;
      }

      Print(
         "[WeightedPriceEA_MultiPosition_Spaced] Data file empty/incomplete; retrying: ",
         g_data_filename
      );

      ArrayResize(g_records, 0);
      g_record_count = 0;
      Sleep(250);
   }

   return false;
}

//+------------------------------------------------------------------+
//| Binary search for a record by bar time                           |
//+------------------------------------------------------------------+
int FindRecordByTime(const datetime bar_time)
{
   int left = 0;
   int right = g_record_count - 1;

   while(left <= right)
   {
      int mid = left + (right - left) / 2;

      if(g_records[mid].time == bar_time)
         return mid;

      if(g_records[mid].time < bar_time)
         left = mid + 1;
      else
         right = mid - 1;
   }

   return -1;
}

//+------------------------------------------------------------------+
//| Get current indicator and market data                            |
//+------------------------------------------------------------------+
bool GetCurrentData(
   const datetime bar_time,
   double &q50,
   double &q95,
   double &q05,
   double &mode
)
{
   if(inp_mode == Optimazer)
   {
      int index = FindRecordByTime(bar_time);

      if(index < 0)
      {
         Print(
            "[WeightedPriceEA_MultiPosition_Spaced] No CSV record for bar time ",
            TimeToString(bar_time, TIME_DATE | TIME_MINUTES),
            ". Bar skipped."
         );

         return false;
      }

      q50 = g_records[index].q50;
      q95 = g_records[index].q95;
      q05 = g_records[index].q05;
      mode = g_records[index].mode;

      g_current_bid = g_records[index].bid;
      g_current_ask = g_records[index].ask;

      return true;
   }

   if(!GetIndicatorValues(q50, q95, q05, mode))
      return false;

   MqlTick tick;

   if(!SymbolInfoTick(_Symbol, tick))
      return false;

   g_current_bid = tick.bid;
   g_current_ask = tick.ask;

   if(inp_mode == BackTest)
   {
      if(!WriteBackTestRecord(
         bar_time,
         q50,
         q95,
         q05,
         mode,
         g_current_bid,
         g_current_ask
      ))
      {
         Print(
            "[WeightedPriceEA_MultiPosition_Spaced] ERROR writing CSV record. Error=",
            GetLastError()
         );

         return false;
      }
   }

   return true;
}

//+------------------------------------------------------------------+
//| Process a new bar                                                |
//+------------------------------------------------------------------+
void ProcessNewBar(const datetime bar_time)
{
   double q50, q95, q05, mode;

   if(!GetCurrentData(bar_time, q50, q95, q05, mode))
   {
      DebugPrint("Data unavailable for this bar.");
      return;
   }

   g_last_q50 = q50;
   g_last_q95 = q95;
   g_last_q05 = q05;
   g_last_mode = mode;

   // BackTest only records data; it never opens or closes trades.
   if(inp_mode == BackTest)
      return;

   bool open_condition = false;

   if(HasOpenCondition())
      open_condition = EvaluateOpenConditions(q50, q95, q05, mode);

   bool open_edge = open_condition && !g_previous_open_condition;
   g_previous_open_condition = open_condition;

   int position_count = CountManagedPositions();

   if(position_count > 0 && HasCloseCondition())
   {
      if(EvaluateCloseConditions(q50, q95, q05, mode))
      {
         DebugPrint(
            StringFormat(
               "CLOSE SIGNAL | positions=%d | Q05=%.5f Q50=%.5f Q95=%.5f Mode=%.5f",
               position_count,
               q05,
               q50,
               q95,
               mode
            )
         );

         CloseAllPositions();
         return;
      }
   }

   if(open_edge)
   {
      int current_positions = CountManagedPositions();

      if(max_positions > 0 &&
         current_positions < max_positions)
      {
         DebugPrint(
            StringFormat(
               "OPEN SIGNAL | Q05=%.5f Q50=%.5f Q95=%.5f Mode=%.5f",
               q05,
               q50,
               q95,
               mode
            )
         );

         // Final gate: preserve all existing entry conditions,
         // but require sufficient distance for subsequent entries.
         if(CanOpenAtCurrentPrice(q50))
            OpenPosition();
      }
      else
      {
         DebugPrint(
            StringFormat(
               "OPEN EDGE DETECTED BUT CAPACITY FULL | positions=%d | max=%d",
               CountManagedPositions(),
               max_positions
            )
         );
      }
   }

   if(debug_mode)
   {
      Print(
         "[WeightedPriceEA_MultiPosition_Spaced] BAR | mode=",
         EnumToString(inp_mode),
         " | time=",
         TimeToString(bar_time, TIME_DATE | TIME_MINUTES),
         " | Bid=",
         DoubleToString(g_current_bid, _Digits),
         " | Ask=",
         DoubleToString(g_current_ask, _Digits),
         " | Q05=",
         DoubleToString(q05, _Digits),
         " | Q50=",
         DoubleToString(q50, _Digits),
         " | Q95=",
         DoubleToString(q95, _Digits),
         " | ModeValue=",
         DoubleToString(mode, _Digits),
         " | Positions=",
         CountManagedPositions(),
         "/",
         max_positions,
         " | OpenCondition=",
         (open_condition ? "1" : "0"),
         " | OpenEdge=",
         (open_edge ? "1" : "0"),
         " | EntryMin=",
         DoubleToString(g_last_min_entry_price, _Digits),
         " | EntryMax=",
         DoubleToString(g_last_max_entry_price, _Digits)
      );
   }
}

//+------------------------------------------------------------------+
//| Initialization                                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   trade.SetExpertMagicNumber(magic_number);

   if(max_positions < 0)
   {
      Print(
         "[WeightedPriceEA_MultiPosition_Spaced] ERROR: max_positions cannot be negative."
      );

      return INIT_PARAMETERS_INCORRECT;
   }

   g_actual_period = CalculateActualPeriod();

   if(inp_mode == Normal)
   {
      if(!CreateIndicator())
         return INIT_FAILED;
   }
   else if(inp_mode == BackTest)
   {
      if(!CreateIndicator())
         return INIT_FAILED;

      if(!OpenBackTestDataFile())
         return INIT_FAILED;
   }
   else if(inp_mode == Optimazer)
   {
      // Deliberately do not create or call the indicator in optimizer mode.
      if(!LoadOptimizerData())
         return INIT_FAILED;
   }
   else
   {
      return INIT_PARAMETERS_INCORRECT;
   }

   g_last_bar_time = iTime(_Symbol, _Period, 0);
   g_previous_open_condition = false;

   g_last_max_entry_price = 0.0;
   g_last_min_entry_price = 0.0;
   g_has_entry_price = false;

   DebugPrint(
      StringFormat(
         "INIT | mode=%s | symbol=%s | timeframe=%s | period=%d | "
         "step=%d | Price_step=%d | max_positions=%d",
         EnumToString(inp_mode),
         _Symbol,
         EnumToString(_Period),
         g_actual_period,
         period_step,
         Price_step,
         max_positions
      )
   );

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Deinitialization                                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(g_indicator_handle != INVALID_HANDLE)
   {
      IndicatorRelease(g_indicator_handle);
      g_indicator_handle = INVALID_HANDLE;
   }

   if(g_data_file != INVALID_HANDLE)
   {
      FileFlush(g_data_file);
      FileClose(g_data_file);
      g_data_file = INVALID_HANDLE;
   }

   Print(
      "[WeightedPriceEA_MultiPosition_Spaced] SUMMARY | mode=",
      EnumToString(inp_mode),
      " | symbol=",
      _Symbol,
      " | timeframe=",
      EnumToString(_Period),
      " | period=",
      g_actual_period,
      " | step=",
      period_step,
      " | Price_step=",
      Price_step,
      " | max_positions=",
      max_positions,
      " | direction=",
      EnumToString(position_type),
      " | O=",
      O01, ",", O02, ",", O03, ",", O04, ",", O05, ",", O06, ",", O07,
      " | C=",
      C01, ",", C02, ",", C03, ",", C04, ",", C05, ",", C06, ",", C07,
      " | opened=",
      g_open_count,
      " | closed=",
      g_close_count,
      " | entry_min=",
      DoubleToString(g_last_min_entry_price, _Digits),
      " | entry_max=",
      DoubleToString(g_last_max_entry_price, _Digits),
      " | data_records=",
      g_record_count
   );
}

//+------------------------------------------------------------------+
//| Tick handler                                                     |
//+------------------------------------------------------------------+
void OnTick()
{
   datetime current_bar_time = iTime(_Symbol, _Period, 0);

   if(current_bar_time == 0 || current_bar_time == g_last_bar_time)
      return;

   g_last_bar_time = current_bar_time;
   ProcessNewBar(current_bar_time);
}
//+------------------------------------------------------------------+
