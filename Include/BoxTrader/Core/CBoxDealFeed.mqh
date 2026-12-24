//+------------------------------------------------------------------+
//| CBoxDealFeed.mqh                                                 |
//| Incremental account history reader with a deal cursor            |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_DEALFEED_MQH
#define CBOXTRADER_DEALFEED_MQH

#property strict

//--- Flat snapshot of one history deal, safe to pass around
struct SBoxDeal
{
   ulong           order_ticket;
   ulong           position_id;
   ENUM_DEAL_ENTRY entry;
   datetime        deal_time;
   double          profit;
};

class CBoxDealFeed
{
private:

   datetime m_from_time;
   long     m_last_time_msc;
   ulong    m_last_ticket;
   bool     m_initialized;

public:

   CBoxDealFeed()
   {
      Reset();
   }

   void Reset()
   {
      m_from_time     = 0;
      m_last_time_msc = 0;
      m_last_ticket   = 0;
      m_initialized   = false;
   }

   //--- Collects deals newer than the last returned one.
   //--- hint_time is the oldest created_time of the tracked boxes and is
   //--- used only for the very first scan.
   bool Collect(const datetime hint_time, SBoxDeal &deals[])
   {
      ArrayResize(deals, 0);

      datetime now = TimeCurrent();

      if(now <= 0)
         return false;

      datetime from_time = m_from_time;

      if(!m_initialized)
      {
         from_time = now;

         if(hint_time > 0 && hint_time < from_time)
            from_time = hint_time;
      }

      if(from_time > now)
         from_time = now;

      if(!HistorySelect(from_time, now))
         return false;

      int total = HistoryDealsTotal();

      long  newest_time   = m_last_time_msc;
      ulong newest_ticket = m_last_ticket;

      for(int i = 0; i < total; i++)
      {
         ulong deal = HistoryDealGetTicket(i);

         if(deal == 0)
            continue;

         long time_msc = HistoryDealGetInteger(deal, DEAL_TIME_MSC);

         if(time_msc < m_last_time_msc ||
            (time_msc == m_last_time_msc && deal <= m_last_ticket))
            continue;

         if(time_msc > newest_time ||
            (time_msc == newest_time && deal > newest_ticket))
         {
            newest_time   = time_msc;
            newest_ticket = deal;
         }

         int count = ArraySize(deals);

         if(ArrayResize(deals, count + 1) != count + 1)
            return false;

         deals[count].order_ticket =
            (ulong)HistoryDealGetInteger(deal, DEAL_ORDER);

         deals[count].position_id =
            (ulong)HistoryDealGetInteger(deal, DEAL_POSITION_ID);

         deals[count].entry =
            (ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal, DEAL_ENTRY);

         deals[count].deal_time =
            (datetime)HistoryDealGetInteger(deal, DEAL_TIME);

         deals[count].profit =
            HistoryDealGetDouble(deal, DEAL_PROFIT) +
            HistoryDealGetDouble(deal, DEAL_SWAP) +
            HistoryDealGetDouble(deal, DEAL_COMMISSION) +
            HistoryDealGetDouble(deal, DEAL_FEE);
      }

      m_last_time_msc = newest_time;
      m_last_ticket   = newest_ticket;
      m_from_time     = now - 1;
      m_initialized   = true;

      return true;
   }
};

#endif // CBOXTRADER_DEALFEED_MQH
//+------------------------------------------------------------------+
