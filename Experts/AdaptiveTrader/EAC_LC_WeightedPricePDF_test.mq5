#property strict
#property version "1.00"
#include <AdaptiveTrader\EAC_LC_WeightedPricePDF.mqh>

input string inp_symbol="";
input ENUM_WPDF_DIRECTION inp_direction=WPDF_DIRECTION_BUY;
input double inp_lots=0.01;
input int inp_max_positions=1;
input int inp_period_base=60;
input int inp_period_step=0;
input int inp_price_step=-2;
input int inp_upper_quantile=95;
input int inp_lower_quantile=5;
input int inp_histogram_bins=100;
input bool inp_debug=false;
input ulong inp_magic=2601001;
input int inp_open_01=0; input int inp_open_02=0; input int inp_open_03=0; input int inp_open_04=0; input int inp_open_05=0; input int inp_open_06=0; input int inp_open_07=0;
input int inp_close_01=0; input int inp_close_02=0; input int inp_close_03=0; input int inp_close_04=0; input int inp_close_05=0; input int inp_close_06=0; input int inp_close_07=0;
input ENUM_MODE inp_mode=MODE_LIVE;
input bool inp_save_to_csv=true;

CEACWeightedPricePDF g_expert;

int OnInit()
  {
   if(!g_expert.setInputs(inp_symbol,inp_direction,inp_lots,inp_max_positions,inp_period_base,inp_period_step,inp_price_step,inp_upper_quantile,inp_lower_quantile,inp_histogram_bins,inp_debug,inp_magic,inp_open_01,inp_open_02,inp_open_03,inp_open_04,inp_open_05,inp_open_06,inp_open_07,inp_close_01,inp_close_02,inp_close_03,inp_close_04,inp_close_05,inp_close_06,inp_close_07))
     { Print("WeightedPricePDF ERROR: invalid inputs"); return INIT_PARAMETERS_INCORRECT; }
   if(!g_expert.setMode(inp_mode) || !g_expert.setDeposit(AccountInfoDouble(ACCOUNT_BALANCE)))
     { Print("WeightedPricePDF ERROR: invalid mode or starting deposit"); return INIT_PARAMETERS_INCORRECT; }
   g_expert.setSaveToCsv(inp_save_to_csv);
   int result=g_expert.m_OnInit();
   if(result!=INIT_SUCCEEDED) Print("WeightedPricePDF ERROR: initialization failed");
   return result;
  }

void OnTick()
  {
   if(!g_expert.m_OnTick()) Print("WeightedPricePDF ERROR: closed M1 bar processing failed");
  }

void OnDeinit(const int reason)
  {
   if(!g_expert.m_OnDeinit(reason)) Print("WeightedPricePDF ERROR: CSV save failed");
  }
