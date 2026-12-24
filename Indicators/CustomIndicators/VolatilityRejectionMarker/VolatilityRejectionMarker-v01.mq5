//+------------------------------------------------------------------+
//|                   VolatilityRejectionMarker.mq5                  |
//+------------------------------------------------------------------+
#property copyright "Senior MQL5 Programmer"
#property version   "1.00"
#property indicator_separate_window
#property indicator_plots 0

input int    ATR_Period      = 14;    // ATR Period
input double ATR_Multiplier  = 1.5;   // Current ATR > Baseline * Multiplier
input double Shadow_MinRatio = 2.0;   // Min Shadow / Body ratio
input int    Level_Duration  = 50;    // Bars the level lasts
input int    Max_Lines       = 4;     // Keep only last N lines

int    m_atr_handle;
double m_atr_array[];
string active_lines[];
//+------------------------------------------------------------------+
//| Simple MA on buffer (100-period)                                 |
//+------------------------------------------------------------------+
int SimpleMAOnBuffer(const int rates_total,
                     const int prev_calculated,
                     const int period,
                     const double &source[],
                     double &result[])
{
   if(rates_total < period) return(0);
   ArraySetAsSeries(result,true);

   int limit = rates_total - period;
   if(prev_calculated > 0)
   {
      limit = rates_total - prev_calculated;
      if(limit < 1) return(rates_total);
      limit += (period - 1);
      if(limit > rates_total - period) limit = rates_total - period;
   }

   double sum = 0.0;
   int calc_limit = rates_total - limit;

   if(calc_limit == rates_total - period)
   {
      for(int j=0; j<period; j++) sum += source[rates_total - period + j];
      result[rates_total - period] = sum / period;
      calc_limit++;
   }

   for(int i=calc_limit; i<rates_total; i++)
   {
      sum = sum + source[i] - source[i - period];
      result[i] = sum / period;
   }
   return(rates_total);
}
//+------------------------------------------------------------------+
//| Init                                                             |
//+------------------------------------------------------------------+
int OnInit()
{
   m_atr_handle = iATR(_Symbol,_Period,ATR_Period);
   if(m_atr_handle==INVALID_HANDLE)
   {
      Print("Failed iATR, error: ",GetLastError());
      return(INIT_FAILED);
   }
   IndicatorSetString(INDICATOR_SHORTNAME,
      StringFormat("VolRej(%d,%.1f,%d)",ATR_Period,Shadow_MinRatio,Level_Duration));
   ArrayResize(active_lines,0);
   return(INIT_SUCCEEDED);
}
//+------------------------------------------------------------------+
//| Deinit                                                           |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(m_atr_handle!=INVALID_HANDLE) IndicatorRelease(m_atr_handle);
   for(int i=0; i<ArraySize(active_lines); i++)
      ObjectDelete(0,active_lines[i]);
   ArrayFree(active_lines);
}
//+------------------------------------------------------------------+
//| Calculate                                                        |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
{
   if(rates_total < 100 + ATR_Period) return(0);

   //--- Copy ATR
   if(CopyBuffer(m_atr_handle,0,0,rates_total,m_atr_array) < rates_total) return(0);
   ArraySetAsSeries(m_atr_array,true);

   //--- MA buffer
   double ma_buffer[];
   ArrayResize(ma_buffer,rates_total);
   ArraySetAsSeries(ma_buffer,true);

   if(SimpleMAOnBuffer(rates_total,prev_calculated,100,m_atr_array,ma_buffer)<=0)
      return(rates_total);

   //--- Process new bars
   int start_idx = (prev_calculated==0) ? 100+ATR_Period : rates_total - (rates_total-prev_calculated);

   for(int i=rates_total-1; i>=start_idx; i--)
   {
      double baseline_atr = ma_buffer[i];
      double cur_atr      = m_atr_array[i];
      if(cur_atr <= baseline_atr * ATR_Multiplier) continue;

      double body = MathAbs(close[i]-open[i]);
      if(body==0) continue;

      double rejection_price = 0.0;
      string obj_name = "";
      color  line_clr = clrNONE;

      // Upper shadow
      double upper = high[i] - MathMax(open[i],close[i]);
      if(upper >= body * Shadow_MinRatio)
      {
         rejection_price = high[i];
         obj_name = StringFormat("VRM_B_%s_%I64d",_Symbol,time[i]);
         line_clr = clrRed;
      }
      else
      {
         // Lower shadow
         double lower = MathMin(open[i],close[i]) - low[i];
         if(lower >= body * Shadow_MinRatio)
         {
            rejection_price = low[i];
            obj_name = StringFormat("VRM_L_%s_%I64d",_Symbol,time[i]);
            line_clr = clrGreen;
         }
      }
      if(rejection_price==0.0) continue;

      // Create line if not exists
      if(ObjectFind(0,obj_name)==-1)
      {
         if(ObjectCreate(0,obj_name,OBJ_HLINE,0,time[i],rejection_price))
         {
            ObjectSetInteger(0,obj_name,OBJPROP_COLOR,line_clr);
            ObjectSetInteger(0,obj_name,OBJPROP_STYLE,STYLE_DASH);
            ObjectSetInteger(0,obj_name,OBJPROP_WIDTH,1);
            ObjectSetInteger(0,obj_name,OBJPROP_SELECTABLE,false);
            ObjectSetInteger(0,obj_name,OBJPROP_BACK,true);

            int end_bar = i + Level_Duration;
            if(end_bar < rates_total)
               ObjectSetInteger(0,obj_name,OBJPROP_TIME,1,time[end_bar]);

            // Track active line
            int sz = ArraySize(active_lines);
            ArrayResize(active_lines,sz+1);
            active_lines[sz] = obj_name;

            // Remove oldest if exceed max
            if(ArraySize(active_lines) > Max_Lines)
            {
               //bool seri = ArrayIsSeries( active_lines);
               ArraySetAsSeries(active_lines,true);
               ObjectDelete(0,active_lines[0]);
               ArrayRemove(active_lines,0,1);
               ArraySetAsSeries(active_lines,false);
            }
         }
      }
   }

   //--- Clean old objects not in active list
   for(int obj=ObjectsTotal(0,0,-1)-1; obj>=0; obj--)
   {
      string name = ObjectName(0,obj);
      if(StringFind(name,"VRM_")!=0) continue;
      bool keep = false;
      for(int k=0; k<ArraySize(active_lines); k++)
         if(active_lines[k]==name) { keep=true; break; }
      if(!keep) ObjectDelete(0,name);
   }

   return(rates_total);
}