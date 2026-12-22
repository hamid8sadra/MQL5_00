//+------------------------------------------------------------------+
//|                                            indicators-v1.0.0.mq5 |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"
//--- 
input int inp_period =12;
ENUM_TIMEFRAMES indicator_period = PERIOD_CURRENT;
int sampeling = inp_period;
ENUM_TIMEFRAMES sampeling_period = indicator_period;


int RSI_h, Stoch_h, MACD_h,ATR_h, CCI_h, STD_h, force_h, momentum_h;

struct StructValues{
   datetime time;
   double RSI, Stoch, MACD,ATR, CCI, STD, force, momentum;
} values[];




//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
//---
   //TesterHideIndicators(true);
   RSI_h = iRSI(_Symbol,indicator_period,14,PRICE_CLOSE);
   Stoch_h = iStochastic(_Symbol,indicator_period,5,3,3,MODE_EMA,STO_LOWHIGH);
   MACD_h = iMACD(_Symbol,indicator_period,12,26,9,PRICE_CLOSE);
   ATR_h = iATR(_Symbol,indicator_period,14);

   CCI_h = iCCI(_Symbol,indicator_period,14,PRICE_CLOSE);
   STD_h = iStdDev(_Symbol,indicator_period,20,0,MODE_SMA,PRICE_CLOSE);
   force_h = iForce(_Symbol,indicator_period,13,MODE_SMA,VOLUME_TICK);
   momentum_h = iMomentum(_Symbol,indicator_period,14,PRICE_CLOSE);
//--- create timer
   EventSetTimer(sampeling*60);
   
//---
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {

  }
//+------------------------------------------------------------------+
//| Expert OnTimer function                                          |
//+------------------------------------------------------------------+
void OnTimer()
  {
   
   uint inx = values.Size();
   if(inx>0 && values[inx-1].time == iTime(_Symbol,sampeling_period,0)) return;
   if(iTime(_Symbol,PERIOD_M1,0) != iTime(_Symbol,sampeling_period,0)) return;
   double array[];
   ArrayResize(values,inx+1,0);
   values[inx].time = iTime(_Symbol,sampeling_period,0);
   
   
   CopyBuffer(RSI_h,0,1,1,array);   values[inx].RSI = array[0];
   CopyBuffer(Stoch_h,0,1,1,array);   values[inx].Stoch = array[0];
   CopyBuffer(MACD_h,0,1,1,array);   values[inx].MACD = array[0];
   CopyBuffer(ATR_h,0,1,1,array);   values[inx].ATR = array[0];
   
   CopyBuffer(CCI_h,0,1,1,array);   values[inx].CCI = array[0];
   CopyBuffer(STD_h,0,1,1,array);   values[inx].STD = array[0];
   CopyBuffer(force_h,0,1,1,array);   values[inx].force = array[0];
   CopyBuffer(momentum_h,0,1,1,array);   values[inx].momentum = array[0];
   
SaveData();
  }
//+------------------------------------------------------------------+
//| SaveData                                                         |
//+------------------------------------------------------------------+
void SaveData()
  {
   static datetime last_month = iTime(_Symbol,PERIOD_MN1,0);
   static int mnumber=-1;
   
   datetime new_month = iTime(_Symbol,PERIOD_MN1,0);
   if(last_month == new_month)return;
   last_month = new_month;
   mnumber++;
   
   string num_string ="";
   if(mnumber<10) num_string = "00"+(string)mnumber;
   if(mnumber>=10 && mnumber<100) num_string = "0"+(string)mnumber;
   if(mnumber>=1000) num_string = (string)mnumber;
   
   string sifix = (string)inp_period;
   string fileName ="ANN\\"+(string)_Symbol+sifix+"_"+num_string+".csv";
  int fileHandle = FileOpen(fileName,FILE_WRITE|FILE_CSV|FILE_COMMON);

   FileWrite(fileHandle
            ,"Time"
            
            ,"RSI" +sifix
            ,"Stoch" +sifix
            ,"MACD" +sifix
            ,"ATR" +sifix

            ,"CCI" +sifix
            ,"STD" +sifix
            ,"force" +sifix
            ,"momentum" +sifix
            );
   for(int i=0; i<(int)values.Size(); i++)
      FileWrite(fileHandle
               ,(string)values[i].time
               
               ,(string)values[i].RSI
               ,(string)values[i].Stoch
               ,(string)values[i].MACD
               ,(string)values[i].ATR

               ,(string)values[i].CCI
               ,(string)values[i].STD
               ,(string)values[i].force
               ,(string)values[i].momentum
               );
   FileClose(fileHandle);   
   ArrayFree(values);
   
  }