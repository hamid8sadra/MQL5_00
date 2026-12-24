//+------------------------------------------------------------------+
//|                                                        Boxes.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#include <MovingAverages.mqh>
//+------------------------------------------------------------------+
//| defines                                                          |
//+------------------------------------------------------------------+
class Boxes{
   color clr;
   public:
      Boxes(color inp_clr){clr = inp_clr;};
      
      ~Boxes(){};
      
      bool Draw(datetime inp_tleft, double inp_plow, datetime inp_tright, double inp_phigh){
         datetime tleft = inp_tleft, tright = inp_tright;
         double phigh = inp_phigh, plow = inp_plow;
         //if(tleft == tright && plow == phigh){if(Draw(inp_tleft)) return(true); else return(false);}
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
         ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
         ObjectSetInteger(0,name,OBJPROP_FILL,false);
         ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_DASH);
      return(true);}
      
      bool Draw(datetime inp_time){
         static datetime t1=0;
         if(inp_time == t1){return(true);}
         t1 = inp_time;
         string name = (string)inp_time+"_";
         ObjectCreate(0,name,OBJ_VLINE,0,inp_time,0);
         ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
         ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_DASH);
      return(true);}
};

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
/*




*/
class BoxDraw{
   int handler_indicator;
   int copy_begin;
   int buffer_index;
   int period_ma;
   ENUM_MA_METHOD ma_mode;
   double level_start;
   double level_end;
   bool direction_up;
   color box_color;
   double indicator_buffer[], ma_buffer[];
   Boxes* Box;
   //---
   public:
      BoxDraw(int inp_handler_indicator,
               int inp_copy_begin,
               int inp_buffer_index,
               int inp_period_ma,
               ENUM_MA_METHOD inp_ma_mode,
               double inp_level_start,
               double inp_level_end,
               bool inp_direction_up,
               color inp_box_color
               ){
               handler_indicator = inp_handler_indicator;
               buffer_index = inp_buffer_index;
               period_ma = inp_period_ma;
               ma_mode = inp_ma_mode;
               level_start = inp_level_start;
               level_end = inp_level_end;
               direction_up = inp_direction_up;
               box_color = inp_box_color;
               Box = new Boxes(box_color);
               copy_begin = inp_copy_begin;
               };
               
      ~BoxDraw(){delete Box;};
      
      void Ontick(){
         int rates_total = BarsCalculated(handler_indicator);
         CopyBuffer(handler_indicator,buffer_index,0,rates_total,indicator_buffer);
         CopyBuffer(handler_indicator,buffer_index,0,rates_total,ma_buffer);
         
         //DebugBreak();
         
         static int prev_calculated = 0;
      if(ma_mode == MODE_SMA) // Simple averaging
         prev_calculated = SimpleMAOnBuffer(rates_total,prev_calculated,copy_begin,period_ma,indicator_buffer,ma_buffer);
      if(ma_mode == MODE_EMA) // Exponential averaging
         prev_calculated = ExponentialMAOnBuffer(rates_total,prev_calculated,copy_begin,period_ma,indicator_buffer,ma_buffer);
      if(ma_mode == MODE_SMMA) // Smoothed averaging
         prev_calculated = SmoothedMAOnBuffer(rates_total,prev_calculated,copy_begin,period_ma,indicator_buffer,ma_buffer);
      if(ma_mode == MODE_LWMA) 
         prev_calculated = LinearWeightedMAOnBuffer(rates_total,prev_calculated,copy_begin,period_ma,indicator_buffer,ma_buffer);
//---
      static datetime box_left=0, box_right=0;
      static double box_dn=0, box_up=0;
      static int box_statr=-1;
      int index0 = rates_total-1;
      double ma0 = ma_buffer[index0], ma1 = ma_buffer[index0-1];
     
      //DebugBreak();
      
      //if((direction_up && ma0>=level_start && ma1<=level_start) || (!direction_up && ma0<=level_start && ma1>=level_start)){
      if((direction_up && ma0>level_start && ma1<level_start)){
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
      
      if((direction_up && ma0<level_end && ma1>level_end)){
         box_left=0;
         box_right=0;
         box_statr=-1;
         box_up=0;
         box_dn=0;
      }
   
      Box.Draw(box_left,box_dn,box_right,box_up);
//---
      };
};









