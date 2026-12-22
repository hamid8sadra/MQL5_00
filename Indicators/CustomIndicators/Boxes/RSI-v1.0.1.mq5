//+------------------------------------------------------------------+
//|                                                          RSI.mq5 |
//|                             Copyright 2000-2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright   "Copyright 2000-2025, MetaQuotes Ltd."
#property link        "https://www.mql5.com"
#property description "Relative Strength Index"
#include <MovingAverages.mqh>
//--- indicator settings
#property indicator_separate_window
#property indicator_minimum 0
#property indicator_maximum 100
#property indicator_level1 30
#property indicator_level2 35
#property indicator_levelstyle STYLE_SOLID
#property indicator_levelcolor clrBlack
#property indicator_buffers 4
#property indicator_plots   2
#property indicator_type1   DRAW_LINE
#property indicator_type2   DRAW_LINE
#property indicator_color1  clrDodgerBlue
#property indicator_color2  clrBlue
#property indicator_width2  2
//--- input parameters
input int InpPeriodRSI=14; // Period
input int InpPeriodMA=5;
input int InpLevelStart = 33;
input int InpLevelEnd = 66;
input bool InpDirectUp = true;
input ENUM_MA_METHOD ma_mode = MODE_SMMA;
input color InpBoxColor = clrRed;
//--- indicator buffers
double    ExtRSIBuffer[];
double    ExtPosBuffer[];
double    ExtNegBuffer[];
double    ExtAvgBuffer[];

int       ExtPeriodRSI;
int       ExtPeriodMA;
//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
void OnInit()
  {
//--- check for input
   if(InpPeriodRSI<1)
     {
      ExtPeriodRSI=14;
      PrintFormat("Incorrect value for input variable InpPeriodRSI = %d. Indicator will use value %d for calculations.",
                  InpPeriodRSI,ExtPeriodRSI);
     }
   else
      ExtPeriodRSI=InpPeriodRSI;
   if(InpPeriodMA<2)
     {
      ExtPeriodMA=2;
      PrintFormat("Incorrect value for input variable InpPeriodMA = %d. Indicator will use value %d for calculations.",
                  InpPeriodMA,ExtPeriodMA);
     }
   else
      ExtPeriodMA=InpPeriodMA;
//--- indicator buffers mapping
   SetIndexBuffer(0,ExtRSIBuffer,INDICATOR_DATA);
   SetIndexBuffer(1,ExtAvgBuffer,INDICATOR_DATA);
   SetIndexBuffer(2,ExtPosBuffer,INDICATOR_CALCULATIONS);
   SetIndexBuffer(3,ExtNegBuffer,INDICATOR_CALCULATIONS);
//--- set accuracy
   IndicatorSetInteger(INDICATOR_DIGITS,2);
//--- sets first bar from what index will be drawn
   PlotIndexSetInteger(0,PLOT_DRAW_BEGIN,ExtPeriodRSI);
   PlotIndexSetInteger(1,PLOT_DRAW_BEGIN,ExtPeriodRSI + ExtPeriodMA);
//--- name for DataWindow and indicator subwindow label
   IndicatorSetString(INDICATOR_SHORTNAME,"RSI("+string(ExtPeriodRSI)+")");
   IndicatorSetDouble(INDICATOR_LEVELVALUE, 0, InpLevelStart);
   IndicatorSetDouble(INDICATOR_LEVELVALUE, 1, InpLevelEnd);
  }
//+------------------------------------------------------------------+
//| Relative Strength Index                                          |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const int begin,
                const double &price[])
  {
   if(rates_total<=ExtPeriodRSI)
      return(0);
//--- preliminary calculations
   int pos=prev_calculated-1;
   if(pos<=ExtPeriodRSI)
     {
      double sum_pos=0.0;
      double sum_neg=0.0;
      //--- first RSIPeriod values of the indicator are not calculated
      ExtRSIBuffer[0]=0.0;
      ExtPosBuffer[0]=0.0;
      ExtNegBuffer[0]=0.0;
      for(int i=1; i<=ExtPeriodRSI; i++)
        {
         ExtRSIBuffer[i]=0.0;
         ExtPosBuffer[i]=0.0;
         ExtNegBuffer[i]=0.0;
         double diff=price[i]-price[i-1];
         sum_pos+=(diff>0?diff:0);
         sum_neg+=(diff<0?-diff:0);
        }
      //--- calculate first visible value
      ExtPosBuffer[ExtPeriodRSI]=sum_pos/ExtPeriodRSI;
      ExtNegBuffer[ExtPeriodRSI]=sum_neg/ExtPeriodRSI;
      if(ExtNegBuffer[ExtPeriodRSI]!=0.0)
         ExtRSIBuffer[ExtPeriodRSI]=100.0-(100.0/(1.0+ExtPosBuffer[ExtPeriodRSI]/ExtNegBuffer[ExtPeriodRSI]));
      else
        {
         if(ExtPosBuffer[ExtPeriodRSI]!=0.0)
            ExtRSIBuffer[ExtPeriodRSI]=100.0;
         else
            ExtRSIBuffer[ExtPeriodRSI]=50.0;
        }
      //--- prepare the position value for main calculation
      pos=ExtPeriodRSI+1;
     }
//--- the main loop of calculations
   for(int i=pos; i<rates_total && !IsStopped(); i++)
     {
      double diff=price[i]-price[i-1];
      ExtPosBuffer[i]=(ExtPosBuffer[i-1]*(ExtPeriodRSI-1)+(diff>0.0?diff:0.0))/ExtPeriodRSI;
      ExtNegBuffer[i]=(ExtNegBuffer[i-1]*(ExtPeriodRSI-1)+(diff<0.0?-diff:0.0))/ExtPeriodRSI;
      if(ExtNegBuffer[i]!=0.0)
         ExtRSIBuffer[i]=100.0-100.0/(1+ExtPosBuffer[i]/ExtNegBuffer[i]);
      else
        {
         if(ExtPosBuffer[i]!=0.0)
            ExtRSIBuffer[i]=100.0;
         else
            ExtRSIBuffer[i]=50.0;
        }
     }

   if(ma_mode == MODE_SMA) // Simple averaging
      SimpleMAOnBuffer(rates_total,prev_calculated,0,ExtPeriodMA,ExtRSIBuffer,ExtAvgBuffer);
   if(ma_mode == MODE_EMA) // Exponential averaging
      ExponentialMAOnBuffer(rates_total,prev_calculated,0,ExtPeriodMA,ExtRSIBuffer,ExtAvgBuffer);
   if(ma_mode == MODE_SMMA) // Smoothed averaging
      SmoothedMAOnBuffer(rates_total,prev_calculated,0,ExtPeriodMA,ExtRSIBuffer,ExtAvgBuffer);
   if(ma_mode == MODE_LWMA) 
      LinearWeightedMAOnBuffer(rates_total,prev_calculated,0,ExtPeriodMA,ExtRSIBuffer,ExtAvgBuffer);

   static datetime box_left=0, box_right=0;
   static double box_dn=0, box_up=0;
   static int box_statr=-1;
   if(InpDirectUp){
      int index0 = rates_total-2;
      double ma0 = ExtAvgBuffer[index0], ma1 = ExtAvgBuffer[index0-1];
      
      if(ma0>=InpLevelStart && ma1<=InpLevelStart){
         if(box_left==0){
            box_left = iTime(_Symbol,PERIOD_CURRENT,0);
            box_right = iTime(_Symbol,PERIOD_CURRENT,0);
            box_statr = index0;
            box_dn = iLow(_Symbol,PERIOD_CURRENT,0);
            box_up = iHigh(_Symbol,PERIOD_CURRENT,0);
         }
         if(box_left!=0)
            box_right = iTime(_Symbol,PERIOD_CURRENT,0);
            for(int i=box_statr; i<rates_total; i++){
               box_dn = MathMin(box_dn,iLow(_Symbol,PERIOD_CURRENT,rates_total-i-1));
               box_up = MathMax(box_up,iHigh(_Symbol,PERIOD_CURRENT,rates_total-i-1));
            }
      }
    
      if(ma0<=InpLevelEnd && ma1>=InpLevelEnd){
         box_left=0;
         box_right=0;
         box_statr=-1;
         box_up=0;
         box_dn=0;
      }
      
      Drow(box_left,box_dn,box_right,box_up);
    
   }
         
      
//--- OnCalculate done. Return new prev_calculated.
   return(rates_total);
  }
//+------------------------------------------------------------------+
      bool Drow(datetime inp_tleft, double inp_plow, datetime inp_tright, double inp_phigh){
         datetime tleft = inp_tleft, tright = inp_tright;
         double phigh = inp_phigh, plow = inp_plow;
         if(tleft == tright && plow == phigh){return(false);}
         if(tleft == tright){return(false);}
         if(tleft > tright){tleft = inp_tright; tright = inp_tleft;}
         if(plow > phigh){plow = inp_phigh; phigh = inp_plow;}
         //---
         static datetime tl=0, tr=0;
         static double pl=0, ph=0;
         if(tright == tr && tleft == tl && plow == pl && phigh == ph){return(true);}
         tl = tleft; tr = tright; pl = plow; ph = phigh;
         //---
         string name = (string)tleft;
         ObjectCreate(0,name,OBJ_RECTANGLE,0,tleft,plow,tright,phigh);
         ObjectSetInteger(0,name,OBJPROP_COLOR,InpBoxColor);
         ObjectSetInteger(0,name,OBJPROP_FILL,false);
         ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_DASH);
      return(true);}