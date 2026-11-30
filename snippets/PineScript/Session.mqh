// Session bar helpers
// v1.1
//
// IsFirstBarRegular: D1 day at this bar differs from the prior bar.
// IsLastBarRegular: this bar ends when the D1 session bar ends.
// IsMarket: intraday bar open lies in the symbol trade session (regular hours).
//   Daily and higher bars count as regular session. With no trade sessions at
//   all, every bar counts as a market bar.
// IsPreMarket / IsPostMarket: intraday bar is in the quote session and outside
//   the trade session, before the first trade open or after the last trade close.
//   Always false on daily and higher timeframes.
// IsFirstBar / IsLastBar: same boundary as the regular-session pair.

enum ENUM_SESSION_KIND
{
   ENUM_SESSION_KIND_NONE = 0,
   ENUM_SESSION_KIND_PRE = 1,
   ENUM_SESSION_KIND_MARKET = 2,
   ENUM_SESSION_KIND_POST = 3
};

class Session
{
   static int OlderBarIndex(const int pos, const bool asSeries)
   {
      if (asSeries)
      {
         return pos + 1;
      }
      return pos - 1;
   }

   static datetime DailyBarEnd(const int d1Shift, const datetime dayOpen)
   {
      if (d1Shift > 0)
      {
         return iTime(_Symbol, PERIOD_D1, d1Shift - 1);
      }
      return dayOpen + (datetime)PeriodSeconds(PERIOD_D1);
   }

   static bool IsIntradayChart()
   {
      return PeriodSeconds(_Period) < PeriodSeconds(PERIOD_D1);
   }

   static datetime BarOpen(const int pos, const datetime &time[])
   {
      const int n = ArraySize(time);
      if (pos < 0 || pos >= n)
      {
         return 0;
      }
      return time[pos];
   }

   // Session bounds come back as seconds from 00:00. Some builds return a full datetime.
   // Result is in [0, 86400). Midnight (86400) is the next day's 0.
   static int SecondsOfDay(const datetime value)
   {
      long seconds = (long)value;
      if (seconds < 0)
      {
         return 0;
      }
      if (seconds >= 86400)
      {
         seconds = seconds % 86400;
      }
      return (int)seconds;
   }

   static bool InRange(const int tod, const int from, const int to)
   {
      if (from == to)
      {
         return from == 0;
      }
      if (from < to)
      {
         return tod >= from && tod < to;
      }
      return tod >= from || tod < to;
   }

   static int Collect(const bool trade, const ENUM_DAY_OF_WEEK day, int &from[], int &to[])
   {
      ArrayResize(from, 0);
      ArrayResize(to, 0);
      for (uint i = 0; i < 16; ++i)
      {
         datetime begin;
         datetime end;
         bool ok;
         if (trade)
         {
            ok = SymbolInfoSessionTrade(_Symbol, day, i, begin, end);
         }
         else
         {
            ok = SymbolInfoSessionQuote(_Symbol, day, i, begin, end);
         }
         if (!ok)
         {
            break;
         }
         int n = ArraySize(from);
         ArrayResize(from, n + 1);
         ArrayResize(to, n + 1);
         from[n] = SecondsOfDay(begin);
         to[n] = SecondsOfDay(end);
      }
      return ArraySize(from);
   }

   static bool InAny(const int tod, const int &from[], const int &to[], const int count)
   {
      for (int i = 0; i < count; ++i)
      {
         if (InRange(tod, from[i], to[i]))
         {
            return true;
         }
      }
      return false;
   }

   static bool RegularBounds(const int &from[], const int &to[], const int count, int &openSec, int &closeSec)
   {
      bool found = false;
      for (int i = 0; i < count; ++i)
      {
         // SecondsOfDay maps a midnight close to 0. That close is the end of the day.
         int end = to[i];
         if (end == 0)
         {
            end = 86400;
         }
         if (from[i] >= end)
         {
            continue;
         }
         if (!found || from[i] < openSec)
         {
            openSec = from[i];
         }
         if (!found || end > closeSec)
         {
            closeSec = end;
         }
         found = true;
      }
      return found;
   }

   static bool HasAnyTradeSession()
   {
      datetime begin;
      datetime end;
      for (int day = 0; day < 7; ++day)
      {
         if (SymbolInfoSessionTrade(_Symbol, (ENUM_DAY_OF_WEEK)day, 0, begin, end))
         {
            return true;
         }
      }
      return false;
   }

   static ENUM_SESSION_KIND Kind(const datetime t)
   {
      if (!IsIntradayChart())
      {
         return ENUM_SESSION_KIND_MARKET;
      }
      if (t <= 0)
      {
         return ENUM_SESSION_KIND_NONE;
      }
      MqlDateTime dt;
      if (!TimeToStruct(t, dt))
      {
         return ENUM_SESSION_KIND_MARKET;
      }
      int tradeFrom[];
      int tradeTo[];
      ENUM_DAY_OF_WEEK day = (ENUM_DAY_OF_WEEK)dt.day_of_week;
      int tradeCount = Collect(true, day, tradeFrom, tradeTo);
      if (tradeCount == 0)
      {
         if (!HasAnyTradeSession())
         {
            return ENUM_SESSION_KIND_MARKET;
         }
         return ENUM_SESSION_KIND_NONE;
      }
      int tod = dt.hour * 3600 + dt.min * 60 + dt.sec;
      if (InAny(tod, tradeFrom, tradeTo, tradeCount))
      {
         return ENUM_SESSION_KIND_MARKET;
      }
      int openSec = 0;
      int closeSec = 0;
      if (!RegularBounds(tradeFrom, tradeTo, tradeCount, openSec, closeSec))
      {
         return ENUM_SESSION_KIND_NONE;
      }
      int quoteFrom[];
      int quoteTo[];
      int quoteCount = Collect(false, day, quoteFrom, quoteTo);
      if (quoteCount == 0 || !InAny(tod, quoteFrom, quoteTo, quoteCount))
      {
         return ENUM_SESSION_KIND_NONE;
      }
      if (tod < openSec)
      {
         return ENUM_SESSION_KIND_PRE;
      }
      if (tod >= closeSec)
      {
         return ENUM_SESSION_KIND_POST;
      }
      return ENUM_SESSION_KIND_NONE;
   }

public:
   static bool IsFirstBarRegular(const int pos, const datetime &time[])
   {
      const int n = ArraySize(time);
      if (pos < 0 || n < 2)
      {
         return false;
      }
      const bool asSeries = ArrayGetAsSeries(time);
      const int idxOlder = OlderBarIndex(pos, asSeries);
      if (idxOlder < 0 || idxOlder >= n)
      {
         return false;
      }
      const datetime tCur = time[pos];
      const datetime tOld = time[idxOlder];
      const int s0 = iBarShift(_Symbol, PERIOD_D1, tCur);
      const int s1 = iBarShift(_Symbol, PERIOD_D1, tOld);
      if (s0 < 0 || s1 < 0)
      {
         return false;
      }
      const datetime d0 = iTime(_Symbol, PERIOD_D1, s0);
      const datetime d1 = iTime(_Symbol, PERIOD_D1, s1);
      return (d0 != d1);
   }

   static bool IsLastBarRegular(const int pos, const datetime &time[])
   {
      const int n = ArraySize(time);
      if (pos < 0 || pos >= n)
      {
         return false;
      }
      const datetime t = time[pos];
      const int dShift = iBarShift(_Symbol, PERIOD_D1, t);
      if (dShift < 0)
      {
         return false;
      }
      const datetime dayOpen = iTime(_Symbol, PERIOD_D1, dShift);
      const datetime dayEnd = DailyBarEnd(dShift, dayOpen);
      const datetime barEnd = t + (datetime)PeriodSeconds(_Period);
      return (dayEnd == barEnd);
   }

   // Latest chart bar only. Conversions pass pos and time so each historical bar is checked.
   static bool IsMarket()
   {
      return Kind(iTime(_Symbol, _Period, 0)) == ENUM_SESSION_KIND_MARKET;
   }

   static bool IsMarket(const int pos, const datetime &time[])
   {
      return Kind(BarOpen(pos, time)) == ENUM_SESSION_KIND_MARKET;
   }

   static bool IsPreMarket(const int pos, const datetime &time[])
   {
      return Kind(BarOpen(pos, time)) == ENUM_SESSION_KIND_PRE;
   }

   static bool IsPostMarket(const int pos, const datetime &time[])
   {
      return Kind(BarOpen(pos, time)) == ENUM_SESSION_KIND_POST;
   }

   static bool IsFirstBar(const int pos, const datetime &time[])
   {
      return IsFirstBarRegular(pos, time);
   }

   static bool IsLastBar(const int pos, const datetime &time[])
   {
      return IsLastBarRegular(pos, time);
   }
};
