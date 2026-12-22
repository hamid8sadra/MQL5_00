
//+------------------------------------------------------------------+
//| Trading_Session.mq5                                              |
//| Optimized Trading Sessions Indicator                             |
//+------------------------------------------------------------------+
#property strict
#property indicator_chart_window
#property indicator_plots 0
#property version "2.10"

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+

input int    max_bar = 2000;
input bool   colorCandle = true;
input bool   dark_mode = false;

input string _a = "";
input string _a1 = "-----------------------------------------------";

input bool   showSession = true;
input bool   sessionFillBackground = true;
input int    sessionLineStyle = 1;

input bool   show_asia = true;
input bool   show_lodon = true;
input bool   show_newyork = true;
input bool   show_name = true;

input string inpAsiaGMT_start = "22:00";
input string inpAsiaGMT_end = "09:00";

input string inpLondonGMT_start = "07:00";
input string inpLondonGMT_end = "16:00";

input string inpNewyorkGMT_start = "13:00";
input string inpNewyorkGMT_end = "22:00";

input string _a0 = "";
input string _a01 = "-----------------------------------------------";


//+------------------------------------------------------------------+
//| Color palette                                                    |
//+------------------------------------------------------------------+

color g_background;
color g_foreground;

color g_bull;
color g_bear;

color g_chartUp;
color g_chartDown;
color g_chartLine;

color g_asia;
color g_london;
color g_newyork;

color g_sessionText;


//+------------------------------------------------------------------+
//| Globals                                                          |
//+------------------------------------------------------------------+

string   g_prefix;
int      g_serverGMTOffset = 0;
datetime g_lastBarTime = 0;
bool     g_initialized = false;


//+------------------------------------------------------------------+
//| Session structure                                                |
//+------------------------------------------------------------------+

struct SSession
{
   string name;
   string start;
   string finish;
   color  clr;
   bool   enabled;
};

SSession sessions[3];


//+------------------------------------------------------------------+
//| Configure color palette                                          |
//+------------------------------------------------------------------+

void ApplyPalette()
{
   if(dark_mode)
   {
      // Dark palette
      g_background = C'30,34,42';
      g_foreground = C'210,215,225';

      g_bull = C'38,166,154';
      g_bear = C'239,83,80';

      g_chartUp = C'38,166,154';
      g_chartDown = C'239,83,80';
      g_chartLine = C'190,195,205';

      g_asia = C'49,90,130';
      g_london = C'48,105,82';
      g_newyork = C'140,94,49';

      g_sessionText = C'220,225,235';
   }
   else
   {
      // Light palette
      g_background = clrWhite;
      g_foreground = C'55,60,65';

      g_bull = C'38,140,120';
      g_bear = C'220,75,65';

      g_chartUp = C'38,140,120';
      g_chartDown = C'220,75,65';
      g_chartLine = C'65,75,85';

      g_asia = C'220,232,248';
      g_london = C'220,240,225';
      g_newyork = C'250,232,210';

      g_sessionText = C'65,70,80';
   }

   // Assign session colors
   sessions[0].clr = g_asia;
   sessions[1].clr = g_london;
   sessions[2].clr = g_newyork;
}


//+------------------------------------------------------------------+
//| Parse HH:MM                                                      |
//+------------------------------------------------------------------+

bool ParseTime(string value, int &minutes)
{
   string parts[];
   ushort separator = StringGetCharacter(":", 0);

   if(StringSplit(value, separator, parts) != 2)
      return false;

   int hour = (int)StringToInteger(parts[0]);
   int minute = (int)StringToInteger(parts[1]);

   if(hour < 0 || hour > 23 || minute < 0 || minute > 59)
      return false;

   minutes = hour * 60 + minute;

   return true;
}


//+------------------------------------------------------------------+
//| Create session timestamp                                         |
//+------------------------------------------------------------------+

datetime MakeSessionTime(datetime day, string value)
{
   MqlDateTime dt;
   TimeToStruct(day, dt);

   int minutes;

   if(!ParseTime(value, minutes))
      return 0;

   dt.hour = minutes / 60;
   dt.min = minutes % 60;
   dt.sec = 0;

   return StructToTime(dt);
}


//+------------------------------------------------------------------+
//| Get GMT offset                                                   |
//+------------------------------------------------------------------+

void UpdateGMTOffset()
{
   g_serverGMTOffset = (int)(TimeTradeServer() - TimeGMT());
}


//+------------------------------------------------------------------+
//| Apply chart settings                                             |
//+------------------------------------------------------------------+

void ApplyChartSettings()
{
   ChartSetInteger(0, CHART_COLOR_BACKGROUND, g_background);
   ChartSetInteger(0, CHART_COLOR_FOREGROUND, g_foreground);

   if(colorCandle)
   {
      ChartSetInteger(0, CHART_COLOR_CANDLE_BULL, g_bull);
      ChartSetInteger(0, CHART_COLOR_CANDLE_BEAR, g_bear);

      ChartSetInteger(0, CHART_COLOR_CHART_UP, g_chartUp);
      ChartSetInteger(0, CHART_COLOR_CHART_DOWN, g_chartDown);
      ChartSetInteger(0, CHART_COLOR_CHART_LINE, g_chartLine);
   }

   // Keep the existing chart grid preference.
   ChartSetInteger(0, CHART_SHOW_GRID, false);
}


//+------------------------------------------------------------------+
//| Get object name                                                  |
//+------------------------------------------------------------------+

string GetSessionObjectName(string name, datetime day)
{
   MqlDateTime dt;
   TimeToStruct(day, dt);

   return g_prefix + name + "_" +
          StringFormat("%04d%02d%02d",
                       dt.year, dt.mon, dt.day);
}


//+------------------------------------------------------------------+
//| Draw or update session rectangle                                 |
//+------------------------------------------------------------------+

void UpdateRectangle(
   string name,
   datetime startTime,
   datetime endTime,
   double sessionHigh,
   double sessionLow,
   color clr
)
{
   bool exists = ObjectFind(0, name) >= 0;

   if(!exists)
   {
      if(!ObjectCreate(0, name, OBJ_RECTANGLE, 0,
                       startTime, sessionHigh,
                       endTime, sessionLow))
         return;

      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
      ObjectSetInteger(0, name, OBJPROP_STYLE,
                       (ENUM_LINE_STYLE)sessionLineStyle);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, name, OBJPROP_FILL,
                       sessionFillBackground);
      ObjectSetInteger(0, name, OBJPROP_BACK, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   }

   ObjectMove(0, name, 0, startTime, sessionHigh);
   ObjectMove(0, name, 1, endTime, sessionLow);
}


//+------------------------------------------------------------------+
//| Draw or update session label                                     |
//+------------------------------------------------------------------+

void UpdateLabel(
   string name,
   datetime startTime,
   double price
)
{
   if(!show_name)
      return;

   string labelName = name + "_LABEL";

   if(ObjectFind(0, labelName) < 0)
   {
      if(!ObjectCreate(0, labelName, OBJ_TEXT, 0,
                       startTime, price))
         return;

      ObjectSetString(0, labelName, OBJPROP_TEXT,
                      StringSubstr(name, StringLen(g_prefix)));

      ObjectSetString(0, labelName, OBJPROP_FONT, "Arial");
      ObjectSetInteger(0, labelName, OBJPROP_FONTSIZE, 8);
      ObjectSetInteger(0, labelName, OBJPROP_COLOR, g_sessionText);
      ObjectSetInteger(0, labelName, OBJPROP_ANCHOR,
                       ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0, labelName, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, labelName, OBJPROP_HIDDEN, true);
   }

   ObjectMove(0, labelName, 0, startTime, price);
}


//+------------------------------------------------------------------+
//| Draw one session                                                 |
//+------------------------------------------------------------------+

void DrawSession(
   const SSession &session,
   datetime gmtDay,
   const datetime &time[],
   const double &high[],
   const double &low[],
   int oldest,
   datetime now,
   bool activeOnly
)
{
   if(!session.enabled || !showSession)
      return;

   datetime startGMT = MakeSessionTime(gmtDay, session.start);
   datetime endGMT = MakeSessionTime(gmtDay, session.finish);

   if(startGMT == 0 || endGMT == 0)
      return;

   if(endGMT <= startGMT)
      endGMT += 86400;

   datetime startTime = startGMT + g_serverGMTOffset;
   datetime endTime = endGMT + g_serverGMTOffset;

   if(activeOnly)
   {
      if(now < startTime || now >= endTime)
         return;
   }

   if(now < startTime)
      return;

   datetime scanEnd = MathMin(endTime, now + 1);

   int first = iBarShift(_Symbol, _Period, startTime, false);
   int last  = iBarShift(_Symbol, _Period, scanEnd, false);

   if(first < 0 || last < 0)
      return;

   first = MathMin(first, oldest);
   last = MathMin(last, oldest);

   if(first < last)
      return;

   double sessionHigh = -DBL_MAX;
   double sessionLow = DBL_MAX;

   bool found = false;

   for(int i = first; i >= last; i--)
   {
      if(time[i] < startTime || time[i] >= endTime)
         continue;

      if(time[i] > now)
         continue;

      if(high[i] > sessionHigh)
         sessionHigh = high[i];

      if(low[i] < sessionLow)
         sessionLow = low[i];

      found = true;
   }

   if(!found)
      return;

   string objectName = GetSessionObjectName(
      session.name, gmtDay
   );

   UpdateRectangle(
      objectName,
      startTime,
      endTime,
      sessionHigh,
      sessionLow,
      session.clr
   );

   UpdateLabel(
      objectName,
      startTime,
      sessionHigh
   );
}


//+------------------------------------------------------------------+
//| Initialize                                                       |
//+------------------------------------------------------------------+

int OnInit()
{
   g_prefix = "TradingSession_" +
              IntegerToString((long)ChartID()) + "_";

   sessions[0].name = "Asia";
   sessions[0].start = inpAsiaGMT_start;
   sessions[0].finish = inpAsiaGMT_end;
   sessions[0].enabled = show_asia;

   sessions[1].name = "London";
   sessions[1].start = inpLondonGMT_start;
   sessions[1].finish = inpLondonGMT_end;
   sessions[1].enabled = show_lodon;

   sessions[2].name = "New York";
   sessions[2].start = inpNewyorkGMT_start;
   sessions[2].finish = inpNewyorkGMT_end;
   sessions[2].enabled = show_newyork;

   int minutes;

   for(int i = 0; i < 3; i++)
   {
      if(!ParseTime(sessions[i].start, minutes) ||
         !ParseTime(sessions[i].finish, minutes))
      {
         Print("Invalid session time: ", sessions[i].name);
         return INIT_PARAMETERS_INCORRECT;
      }
   }

   ApplyPalette();
   UpdateGMTOffset();
   ApplyChartSettings();

   IndicatorSetString(
      INDICATOR_SHORTNAME,
      dark_mode ? "Trading Session (Dark)" :
                  "Trading Session (Light)"
   );

   return INIT_SUCCEEDED;
}


//+------------------------------------------------------------------+
//| Deinitialize                                                     |
//+------------------------------------------------------------------+

void OnDeinit(const int reason)
{
   ObjectsDeleteAll(0, g_prefix);
   ChartRedraw();
}


//+------------------------------------------------------------------+
//| Calculate                                                        |
//+------------------------------------------------------------------+

int OnCalculate(
   const int rates_total,
   const int prev_calculated,
   const datetime &time[],
   const double &open[],
   const double &high[],
   const double &low[],
   const double &close[],
   const long &tick_volume[],
   const long &volume[],
   const int &spread[]
)
{
   if(rates_total < 1)
      return 0;

   ArraySetAsSeries(time, true);
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low, true);

   // Skip repeated ticks within the same candle.
   if(g_initialized && time[0] == g_lastBarTime)
      return rates_total;

   g_lastBarTime = time[0];

   UpdateGMTOffset();

   int oldest = MathMin(rates_total - 1, max_bar - 1);

   datetime now = time[0];

   // ---------------------------------------------------------------
   // INITIAL CALCULATION
   // ---------------------------------------------------------------

   if(!g_initialized)
   {
      datetime oldestGMT = time[oldest] - g_serverGMTOffset;
      datetime newestGMT = time[0] - g_serverGMTOffset;

      MqlDateTime dt;
      TimeToStruct(oldestGMT, dt);

      dt.hour = 0;
      dt.min = 0;
      dt.sec = 0;

      datetime firstDay = StructToTime(dt) - 86400;
      datetime lastDay = newestGMT + 86400;

      for(datetime day = firstDay;
          day <= lastDay;
          day += 86400)
      {
         for(int s = 0; s < 3; s++)
         {
            DrawSession(
               sessions[s],
               day,
               time,
               high,
               low,
               oldest,
               now,
               false
            );
         }
      }

      g_initialized = true;

      ChartRedraw();

      return rates_total;
   }

   // ---------------------------------------------------------------
   // INCREMENTAL CALCULATION
   // ---------------------------------------------------------------

   datetime currentGMT = now - g_serverGMTOffset;

   MqlDateTime dt;
   TimeToStruct(currentGMT, dt);

   dt.hour = 0;
   dt.min = 0;
   dt.sec = 0;

   datetime today = StructToTime(dt);

   for(int dayOffset = -1; dayOffset <= 0; dayOffset++)
   {
      datetime day = today + dayOffset * 86400;

      for(int s = 0; s < 3; s++)
      {
         DrawSession(
            sessions[s],
            day,
            time,
            high,
            low,
            oldest,
            now,
            true
         );
      }
   }

   ChartRedraw();

   return rates_total;
}
//+------------------------------------------------------------------+
