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
//   A session that crosses midnight stays in that window. After its close the
//   gap is post-market, then pre-market up to the next open.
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

   // Linear sessions use the earliest open and latest close: [openSec, closeSec).
   // A session whose close is earlier than its open crosses midnight (22:00-02:00).
   // SecondsOfDay folds that next-day close onto this morning, so from > to.
   // The window then wraps: [openSec, 86400) and [0, closeSec), and closeSec < openSec.
   static bool RegularBounds(const int &from[], const int &to[], const int count, int &openSec, int &closeSec)
   {
      bool found = false;
      int wrapFrom[];
      int wrapTo[];
      ArrayResize(wrapFrom, 0);
      ArrayResize(wrapTo, 0);
      for (int i = 0; i < count; ++i)
      {
         // SecondsOfDay maps a midnight close to 0. That close is the end of the day.
         int end = to[i];
         if (end == 0)
         {
            end = 86400;
         }
         if (from[i] == end)
         {
            continue;
         }
         if (from[i] > end)
         {
            int n = ArraySize(wrapFrom);
            ArrayResize(wrapFrom, n + 1);
            ArrayResize(wrapTo, n + 1);
            wrapFrom[n] = from[i];
            wrapTo[n] = end;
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
      if (ArraySize(wrapFrom) == 0)
      {
         return found;
      }
      int linOpen = 0;
      int linClose = 0;
      if (found)
      {
         linOpen = openSec;
         linClose = closeSec;
      }
      return BoundsIncludingWraps(found, linOpen, linClose, wrapFrom, wrapTo, openSec, closeSec);
   }

   // Smallest window that covers the linear envelope and every overnight session.
   // Breaks inside that window stay inside it. The longest remaining gap is the
   // off-hours stretch between the last close and the next open.
   static bool BoundsIncludingWraps(const bool hasLinear, const int linOpen, const int linClose,
      const int &wrapFrom[], const int &wrapTo[], int &openSec, int &closeSec)
   {
      int fromSeg[];
      int toSeg[];
      ArrayResize(fromSeg, 0);
      ArrayResize(toSeg, 0);
      if (hasLinear)
      {
         ArrayResize(fromSeg, 1);
         ArrayResize(toSeg, 1);
         fromSeg[0] = linOpen;
         toSeg[0] = linClose;
      }
      int n = ArraySize(fromSeg);
      int wrapCount = ArraySize(wrapFrom);
      for (int w = 0; w < wrapCount; ++w)
      {
         ArrayResize(fromSeg, n + 2);
         ArrayResize(toSeg, n + 2);
         fromSeg[n] = wrapFrom[w];
         toSeg[n] = 86400;
         fromSeg[n + 1] = 0;
         toSeg[n + 1] = wrapTo[w];
         n += 2;
      }
      if (n == 0)
      {
         return false;
      }
      for (int a = 1; a < n; ++a)
      {
         int start = fromSeg[a];
         int end = toSeg[a];
         int b = a;
         while (b > 0 && fromSeg[b - 1] > start)
         {
            fromSeg[b] = fromSeg[b - 1];
            toSeg[b] = toSeg[b - 1];
            b--;
         }
         fromSeg[b] = start;
         toSeg[b] = end;
      }
      int merged = 0;
      for (int s = 0; s < n; ++s)
      {
         if (merged == 0 || fromSeg[s] > toSeg[merged - 1])
         {
            fromSeg[merged] = fromSeg[s];
            toSeg[merged] = toSeg[s];
            merged++;
         }
         else if (toSeg[s] > toSeg[merged - 1])
         {
            toSeg[merged - 1] = toSeg[s];
         }
      }
      int bestLen = -1;
      int bestFrom = 0;
      int bestTo = 0;
      for (int g = 0; g < merged - 1; ++g)
      {
         int gapFrom = toSeg[g];
         int gapTo = fromSeg[g + 1];
         int len = gapTo - gapFrom;
         if (len > bestLen)
         {
            bestLen = len;
            bestFrom = gapFrom;
            bestTo = gapTo;
         }
      }
      int circFrom = toSeg[merged - 1];
      int circTo = fromSeg[0];
      int circLen = (86400 - circFrom) + circTo;
      if (circLen > 0 && circLen >= bestLen)
      {
         bestLen = circLen;
         bestFrom = circFrom;
         bestTo = circTo;
      }
      if (bestLen <= 0)
      {
         openSec = 0;
         closeSec = 86400;
         return true;
      }
      // Circular gap: [bestTo, bestFrom) sits on this day, so bestTo < bestFrom.
      // Interior gap: the window wraps, open is bestTo and close is bestFrom.
      openSec = bestTo;
      closeSec = bestFrom;
      return true;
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
      if (openSec <= closeSec)
      {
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
      // Trade window crosses midnight: [openSec, 86400) and [0, closeSec).
      // This bar is outside every trade session. A break inside the window is
      // neither pre nor post. The gap [closeSec, openSec) is after the close,
      // then before the next open.
      if (tod >= openSec || tod < closeSec)
      {
         return ENUM_SESSION_KIND_NONE;
      }
      int mid = closeSec + (openSec - closeSec) / 2;
      if (tod < mid)
      {
         return ENUM_SESSION_KIND_POST;
      }
      return ENUM_SESSION_KIND_PRE;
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
