#property strict
#property version "1.00"
#include <AdaptiveTrader\EAC_WeightedPricePDF.mqh>

enum ENUM_EA_TEST_MODE { MODE_LIVE_EA, MODE_BACKTEST_SIM_EA };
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
input int inp_O01=0; input int inp_O02=0; input int inp_O03=0; input int inp_O04=0; input int inp_O05=0; input int inp_O06=0; input int inp_O07=0;
input int inp_C01=0; input int inp_C02=0; input int inp_C03=0; input int inp_C04=0; input int inp_C05=0; input int inp_C06=0; input int inp_C07=0;
input ENUM_EA_TEST_MODE inp_test_mode=MODE_LIVE_EA;
input bool inp_save_to_csv=true;

CEACWeightedPricePDF g_expert;
datetime g_start=0;

int OnInit() {
 g_start=iTime(StringLen(inp_symbol)==0?_Symbol:inp_symbol,PERIOD_M1,1);
 if(g_start<=0){Print("WeightedPricePDF ERROR: cannot obtain first closed M1 time");return INIT_FAILED;}
 if(!g_expert.setInputs(inp_symbol,inp_direction,inp_lots,inp_max_positions,inp_period_base,inp_period_step,inp_price_step,inp_upper_quantile,inp_lower_quantile,inp_histogram_bins,inp_debug,inp_magic,inp_O01,inp_O02,inp_O03,inp_O04,inp_O05,inp_O06,inp_O07,inp_C01,inp_C02,inp_C03,inp_C04,inp_C05,inp_C06,inp_C07)){Print("WeightedPricePDF ERROR: invalid inputs");return INIT_PARAMETERS_INCORRECT;}
 g_expert.setSaveToCsv(inp_save_to_csv);
 if(inp_test_mode==MODE_BACKTEST_SIM_EA){Print("WeightedPricePDF: simulation collection starts at ",TimeToString(g_start,TIME_DATE|TIME_SECONDS));return INIT_SUCCEEDED;}
 g_expert.setMode(MODE_LIVE);g_expert.setDeposit(AccountInfoDouble(ACCOUNT_BALANCE));int result=g_expert.m_OnInit();if(result!=INIT_SUCCEEDED)Print("WeightedPricePDF ERROR: live initialization failed");return result;
}
void OnTick(){if(inp_test_mode==MODE_LIVE_EA&&!g_expert.m_OnTick())Print("WeightedPricePDF ERROR: closed-bar processing failed");}
void OnDeinit(const int reason){datetime finish=iTime(StringLen(inp_symbol)==0?_Symbol:inp_symbol,PERIOD_M1,1);if(inp_test_mode==MODE_LIVE_EA){if(!g_expert.m_OnDeinit(reason))Print("WeightedPricePDF ERROR: CSV save failed");return;}if(finish<g_start){Print("WeightedPricePDF ERROR: invalid tester interval");return;}g_expert.setMode(MODE_BACKTEST_SIM);STrade trades[];SBalancePoint points[];SIndicatorSample samples[];double progress=0;if(!g_expert.backtestSim(g_start,finish,1000.0,trades,points,samples,progress)){Print("WeightedPricePDF simulation failed at ",DoubleToString(progress,1),"%");return;}Print("WeightedPricePDF simulation completed: ",ArraySize(trades)," trades");if(inp_save_to_csv&&!g_expert.saveTocsv())Print("WeightedPricePDF ERROR: CSV save failed");}
