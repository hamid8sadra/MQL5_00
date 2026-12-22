#ifndef EAC_LC_WEIGHTEDPRICEPDF_MQH
#define EAC_LC_WEIGHTEDPRICEPDF_MQH
#property strict
#include <Trade/Trade.mqh>
#include "IndC_WeightedPricePDF.mqh"

enum ENUM_MODE { MODE_LIVE, MODE_CLOSING };
enum ENUM_SIGNAL { BUY, SELL, CLOSE, NA };
enum ENUM_WPDF_DIRECTION { WPDF_DIRECTION_BUY, WPDF_DIRECTION_SELL };
struct STrade { datetime openTime,closeTime; double openPrice,closePrice,lots; int direction; double profit,profit_max,profit_min,commission,swap; ulong ticket,magic; string comment,symbol; };
struct SBalancePoint { datetime time; double balance,equity; };
struct SIndicatorSample { datetime time; string values; ENUM_SIGNAL signal; };

class CEACWeightedPricePDF
  {
private:
   string m_symbol; ENUM_WPDF_DIRECTION m_direction; double m_lots,m_deposit; int m_max_positions,m_period_base,m_period_step,m_price_step,m_upper,m_lower,m_bins; bool m_debug,m_save,m_initialized,m_previous_open,m_has_entry; ulong m_magic; int m_open[7],m_close[7]; ENUM_MODE m_mode;
   CTrade m_trade; CWeightedPricePDF m_pdf; string m_buffer_names[]; datetime m_last_bar; double m_min_entry,m_max_entry,m_balance;
   STrade m_Trade[]; SBalancePoint m_BalancePoint[]; SIndicatorSample m_IndicatorSample[];
   int ActualPeriod() const { int p=(int)((double)m_period_base*MathPow(1.6,m_period_step)); return p<1?1:p; }
   bool RulesValid(const int &a[]) const { for(int i=0;i<7;i++) if(a[i]!=0 && a[i]!=1 && a[i]!=-1) return false; return true; }
   bool HasRules(const int &a[]) const { for(int i=0;i<7;i++) if(a[i]!=0) return true; return false; }
   bool Compare(double a,double b,int r) const { return r==0 || (r==1 && a>b) || (r==-1 && a<b); }
   bool Evaluate(double bid,double ask,double q50,double qup,double qdn,double mode,const int &r[]) const { double p=m_direction==WPDF_DIRECTION_BUY?ask:bid; return Compare(p,q50,r[0])&&Compare(p,qup,r[1])&&Compare(p,qdn,r[2])&&Compare(p,mode,r[3])&&Compare(mode,q50,r[4])&&Compare(mode,qup,r[5])&&Compare(mode,qdn,r[6]); }
   bool GetValues(datetime t,double &v[]) { if(!m_pdf.get_buffers_values(t,v)||ArraySize(v)!=ArraySize(m_buffer_names)) return false; for(int i=0;i<ArraySize(v);i++) if(!MathIsValidNumber(v[i])||v[i]==EMPTY_VALUE) return false; return true; }
   bool ManagedSelected() const { return PositionGetString(POSITION_SYMBOL)==m_symbol && (ulong)PositionGetInteger(POSITION_MAGIC)==m_magic; }
   int ManagedCount() const { int n=0; for(int i=PositionsTotal()-1;i>=0;i--) { ulong t=PositionGetTicket(i); if(t>0&&ManagedSelected()) n++; } return n; }
   bool Profit(string symbol,ENUM_ORDER_TYPE type,double volume,double open,double close,double &out) const { if(!OrderCalcProfit(type,symbol,volume,open,close,out)||!MathIsValidNumber(out)) return false; out=NormalizeDouble(out,2); return true; }
   bool AddSample(datetime t,double &v[],ENUM_SIGNAL s) { int n=ArraySize(m_IndicatorSample); if(ArrayResize(m_IndicatorSample,n+1)!=n+1) return false; string text=""; for(int i=0;i<ArraySize(v);i++){ if(i>0) text+=","; text+=DoubleToString(v[i],(int)SymbolInfoInteger(m_symbol,SYMBOL_DIGITS)); } m_IndicatorSample[n].time=t;m_IndicatorSample[n].values=text;m_IndicatorSample[n].signal=s;return true; }
   bool AddBalance(datetime t,double bal,double eq) { int n=ArraySize(m_BalancePoint);if(ArrayResize(m_BalancePoint,n+1)!=n+1)return false;m_BalancePoint[n].time=t;m_BalancePoint[n].balance=NormalizeDouble(bal,2);m_BalancePoint[n].equity=NormalizeDouble(eq,2);return true; }
   bool CsvField(string s,string &out) const { StringReplace(s,"\"","\"\""); out="\""+s+"\""; return true; }
   bool SaveOne(string name,string header,string &rows[]) { int h=FileOpen(name,FILE_CSV|FILE_WRITE|FILE_ANSI|FILE_COMMON,';'); if(h==INVALID_HANDLE)return false; FileWriteString(h,header+"\r\n"); for(int i=0;i<ArraySize(rows);i++) FileWriteString(h,rows[i]+"\r\n"); FileClose(h); return true; }
public:
   //--- Initialize defaults; returns nothing.
   CEACWeightedPricePDF() { m_symbol=_Symbol;m_direction=WPDF_DIRECTION_BUY;m_lots=0.01;m_deposit=1000.0;m_max_positions=1;m_period_base=60;m_period_step=0;m_price_step=-2;m_upper=95;m_lower=5;m_bins=100;m_debug=false;m_save=true;m_magic=2601001;m_mode=MODE_LIVE;m_initialized=false;m_previous_open=false;m_has_entry=false;m_last_bar=0;m_min_entry=0;m_max_entry=0;m_balance=1000;ArrayInitialize(m_open,0);ArrayInitialize(m_close,0); }
   //--- Set execution mode; params: mode; returns true for a supported value.
   bool setMode(ENUM_MODE mode) { if(mode!=MODE_LIVE && mode!=MODE_CLOSING)return false;m_mode=mode;return true; }
   //--- Set virtual starting deposit; params: deposit; returns true if positive and finite.
   bool setDeposit(double deposit) { if(!MathIsValidNumber(deposit)||deposit<=0)return false;m_deposit=NormalizeDouble(deposit,2);return true; }
   //--- Set CSV autosave; params: enabled; returns nothing.
   void setSaveToCsv(bool enabled) { m_save=enabled; }
   //--- Configure expert and indicator; params: settings then seven open and seven close rules; returns accepted.
   bool setInputs(string symbol="",ENUM_WPDF_DIRECTION direction=WPDF_DIRECTION_BUY,double lots=0.01,int max_positions=1,int period_base=60,int period_step=0,int price_step=-2,int upper=95,int lower=5,int bins=100,bool debug=false,ulong magic=2601001,int o1=0,int o2=0,int o3=0,int o4=0,int o5=0,int o6=0,int o7=0,int c1=0,int c2=0,int c3=0,int c4=0,int c5=0,int c6=0,int c7=0) { m_symbol=StringLen(symbol)==0?_Symbol:symbol;m_direction=direction;m_lots=lots;m_max_positions=max_positions;m_period_base=period_base;m_period_step=period_step;m_price_step=price_step;m_upper=upper;m_lower=lower;m_bins=bins;m_debug=debug;m_magic=magic;m_open[0]=o1;m_open[1]=o2;m_open[2]=o3;m_open[3]=o4;m_open[4]=o5;m_open[5]=o6;m_open[6]=o7;m_close[0]=c1;m_close[1]=c2;m_close[2]=c3;m_close[3]=c4;m_close[4]=c5;m_close[5]=c6;m_close[6]=c7;return (direction==WPDF_DIRECTION_BUY||direction==WPDF_DIRECTION_SELL)&&lots>0&&max_positions>=0&&period_base>0&&ActualPeriod()>=30&&upper>=65&&upper<=95&&lower>=5&&lower<=35&&lower<upper&&bins>=5&&bins<=100&&RulesValid(m_open)&&RulesValid(m_close)&&SymbolSelect(m_symbol,true); }
   //--- Initialize indicator/trade state; returns INIT code.
   int m_OnInit() { string cfg=StringFormat("%s,%d,%d,%d,%d,%s",m_symbol,ActualPeriod(),m_upper,m_lower,m_bins,m_debug?"true":"false");if(!m_pdf.set_inputs(cfg)||!m_pdf.get_buffers_names(m_buffer_names)||ArraySize(m_buffer_names)!=4||m_buffer_names[0]!="Q50"||m_buffer_names[1]!="QUP"||m_buffer_names[2]!="QDN"||m_buffer_names[3]!="Mode")return INIT_FAILED;m_trade.SetExpertMagicNumber(m_magic);m_last_bar=iTime(m_symbol,PERIOD_M1,0);m_balance=m_deposit;m_initialized=true;return INIT_SUCCEEDED; }
   //--- Process new closed M1 bar; params: none; returns false on unavailable/invalid bar data.
   bool m_OnTick() { if(!m_initialized)return false;datetime cur=iTime(m_symbol,PERIOD_M1,0);if(cur==0||cur==m_last_bar)return true;m_last_bar=cur;datetime t=iTime(m_symbol,PERIOD_M1,1);double v[];if(t<=0||!GetValues(t,v))return false;MqlTick tick;if(!SymbolInfoTick(m_symbol,tick)||tick.bid<=0||tick.ask<tick.bid)return false;double q50=v[0],qup=v[1],qdn=v[2],md=v[3];bool oc=HasRules(m_open)&&Evaluate(tick.bid,tick.ask,q50,qup,qdn,md,m_open),edge=oc&&!m_previous_open;m_previous_open=oc;int count=ManagedCount();bool xc=count>0&&HasRules(m_close)&&Evaluate(tick.bid,tick.ask,q50,qup,qdn,md,m_close);ENUM_SIGNAL sig=xc?CLOSE:(oc?(m_direction==WPDF_DIRECTION_BUY?BUY:SELL):NA);if(xc){for(int i=PositionsTotal()-1;i>=0;i--){ulong ticket=PositionGetTicket(i);if(ticket>0&&ManagedSelected()&&!m_trade.PositionClose(ticket))return false;}if(ManagedCount()==0)m_has_entry=false;}else if(edge&&m_mode==MODE_LIVE&&m_max_positions>0&&count<m_max_positions){double p=m_direction==WPDF_DIRECTION_BUY?tick.ask:tick.bid,dist=p*MathPow(1.6,m_price_step)/100.0;if(!m_has_entry||(MathIsValidNumber(dist)&&dist>0&&(p>m_max_entry+dist||p<m_min_entry-dist))){bool ok=m_direction==WPDF_DIRECTION_BUY?m_trade.Buy(m_lots,m_symbol,0,0,0,"EA_L3_WeightedPricePDF"):m_trade.Sell(m_lots,m_symbol,0,0,0,"EA_L3_WeightedPricePDF");if(!ok)return false;double ep=m_trade.ResultPrice();if(ep<=0)ep=p;if(!m_has_entry){m_min_entry=ep;m_max_entry=ep;m_has_entry=true;}else{m_min_entry=MathMin(m_min_entry,ep);m_max_entry=MathMax(m_max_entry,ep);}}}if(!AddSample(t,v,sig))return false;double equity=m_balance;for(int i=PositionsTotal()-1;i>=0;i--){ulong ticket=PositionGetTicket(i);if(ticket==0||!ManagedSelected())continue;ENUM_POSITION_TYPE ty=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);double op=PositionGetDouble(POSITION_PRICE_OPEN),vol=PositionGetDouble(POSITION_VOLUME),cl=ty==POSITION_TYPE_BUY?tick.bid:tick.ask,pf;if(!Profit(m_symbol,ty==POSITION_TYPE_BUY?ORDER_TYPE_BUY:ORDER_TYPE_SELL,vol,op,cl,pf))return false;equity+=pf;}if(!AddBalance(t,m_balance,equity))return false;if(m_save&&!saveTocsv())return false;return true; }
   //--- Deinitialize and persist; params: reason; returns true when saved.
   bool m_OnDeinit(int reason) { m_initialized=false;return !m_save||saveTocsv(); }
   //--- Return a trade by zero-based index; params: index,out; returns false if absent.
   bool getTrade(int index,STrade &out) const { if(index<0||index>=ArraySize(m_Trade))return false;out=m_Trade[index];return true; }
   //--- Return balance point by zero-based index; params: index,out; returns false if absent.
   bool getBalancePoint(int index,SBalancePoint &out) const { if(index<0||index>=ArraySize(m_BalancePoint))return false;out=m_BalancePoint[index];return true; }
   //--- Return indicator sample by zero-based index; params: index,out; returns false if absent.
   bool getIndicatorSample(int index,SIndicatorSample &out) const { if(index<0||index>=ArraySize(m_IndicatorSample))return false;out=m_IndicatorSample[index];return true; }
   //--- Save all three result arrays to Common Files; params: none; returns success.
   bool saveTocsv() { string tr[],bp[],is[];for(int i=0;i<ArraySize(m_Trade);i++){STrade x=m_Trade[i];string c,s;CsvField(x.comment,c);CsvField(x.symbol,s);int n=ArraySize(tr);ArrayResize(tr,n+1);tr[n]=StringFormat("%s;%s;%s;%s;%.2f;%d;%.2f;%.2f;%.2f;%.2f;%.2f;%I64u;%I64u;%s;%s",TimeToString(x.openTime,TIME_DATE|TIME_SECONDS),TimeToString(x.closeTime,TIME_DATE|TIME_SECONDS),DoubleToString(x.openPrice,_Digits),DoubleToString(x.closePrice,_Digits),x.lots,x.direction,x.profit,x.profit_max,x.profit_min,x.commission,x.swap,x.ticket,x.magic,c,s);}for(int i=0;i<ArraySize(m_BalancePoint);i++){int n=ArraySize(bp);ArrayResize(bp,n+1);bp[n]=StringFormat("%s;%.2f;%.2f",TimeToString(m_BalancePoint[i].time,TIME_DATE|TIME_SECONDS),m_BalancePoint[i].balance,m_BalancePoint[i].equity);}for(int i=0;i<ArraySize(m_IndicatorSample);i++){int n=ArraySize(is);ArrayResize(is,n+1);string c;CsvField(m_IndicatorSample[i].values,c);is[n]=StringFormat("%s;%s;%s",TimeToString(m_IndicatorSample[i].time,TIME_DATE|TIME_SECONDS),c,EnumToString(m_IndicatorSample[i].signal));}string prefix=m_symbol+"_"+(string)m_magic+"_";return SaveOne(prefix+"Trades.csv","openTime;closeTime;openPrice;closePrice;lots;direction;profit;profit_max;profit_min;commission;swap;ticket;magic;comment;symbol",tr)&&SaveOne(prefix+"BalancePoint.csv","time;balance;equity",bp)&&SaveOne(prefix+"IndicatorSample.csv","time;values;signal",is); }
  };
#endif
