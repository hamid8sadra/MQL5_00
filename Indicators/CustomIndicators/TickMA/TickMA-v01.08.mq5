//+------------------------------------------------------------------+
//|                                                TickMA-v01.00.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
#property description "Tick Moving Average"

#property indicator_separate_window
#property indicator_buffers 1
#property indicator_plots   1
//--- plot close
#property indicator_label1  "trend"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrMagenta
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2

//--- input parameters
enum trendModEnum {quaintile,Percentile};

input trendModEnum  trendMod = quaintile;

input int   inp_TrendTune=12;

input double   inp_QLevel = 0.9;

double step = MathPow(M_E,0.5);
int tickTrendPeriod = (int)MathPow(step,inp_TrendTune);
//--- indicator buffers
double         trendBuffer[],tpBuffer[],slBuffer[];
int db;
string db_filename="tickma.sqlite";
//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
  {
//--- indicator buffers mapping
   SetIndexBuffer(0,trendBuffer,INDICATOR_DATA);
//---
   db = DatabaseOpen(db_filename,DATABASE_OPEN_CREATE|DATABASE_OPEN_READWRITE|DATABASE_OPEN_MEMORY);
   DatabaseExecute(db, "DROP TABLE IF EXISTS TICKS");
      DatabaseExecute(db, "CREATE TABLE TICKS(" 
                          "TIME        INT   NOT NULL," 
                          "BID         REAL," 
                          "ASK         REAL," 
                          "LAST        REAL," 
                          "VOLUME      INT," 
                          "TIMEMSC     INT," 
                          "FLAGS       INT," 
                          "VOLUMEREAL  REAL);");
//---
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Custom indicator iteration function                              |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const int begin,
                const double &price[])
  {
//--- runtime

   saveTicks();
   
//--- return value of prev_calculated for next call
   return(rates_total);
  }
//+------------------------------------------------------------------+
void saveTicks(){
   MqlTick tick;
   SymbolInfoTick(_Symbol,tick);
   datetime     time          = tick.time;
   double       bid           =tick.bid; 
   double       ask           = tick.ask; 
   double       last          = tick.last; 
   ulong        volume        = tick.volume; 
   long         time_msc      = tick.time_msc;  
   uint         flags         = tick.flags;
   double       volume_real   = tick.volume_real;
   
   string request_text = StringFormat("INSERT INTO TICKS (TIME,BID,ASK,LAST,VOLUME,TIMEMSC,FLAGS,VOLUMEREAL)"
                                       "VALUES (%d,%G,%G,%G,%d,%d,%d,%G)",
                                       time,bid,ask,last,volume,time_msc,flags,volume_real);
   DatabaseTransactionBegin(db);
   if(!DatabaseExecute(db,request_text))
      DatabaseTransactionRollback(db);
   DatabaseTransactionCommit(db);
   DebugBreak();
}
/*


*/