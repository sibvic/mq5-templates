// PineScript timeframe.* functions
// v1.4

class Timeframe
{
public:
   static string Period()
   {
      if (_Period == PERIOD_M1) { return "1"; }
      if (_Period == PERIOD_M5) { return "5"; }
      if (_Period == PERIOD_M15) { return "15"; }
      if (_Period == PERIOD_M30) { return "30"; }
      if (_Period == PERIOD_H1) { return "60"; }
      if (_Period == PERIOD_H4) { return "240"; }
      if (_Period == PERIOD_D1) { return "D"; }
      if (_Period == PERIOD_W1) { return "W"; }
      if (_Period == PERIOD_MN1) { return "M"; }
      return "1";
   }
   
   static bool IsDaily()
   {
      return _Period == PERIOD_D1;
   }
   
   static bool IsWeekly()
   {
      return _Period == PERIOD_W1;
   }
   
   static bool IsMonthly()
   {
      return _Period == PERIOD_MN1;
   }
   
   static int InSeconds(string resolution)
   {
      if (resolution == NULL || StringLen(resolution) == 0)
      {
         return 0;
      }
      if (resolution == "t")
      {
         return 1;
      }
      string suffix = LastChar(resolution);
      if (resolution == "D" || suffix == "D")
      {
         int days = resolution == "D" ? 1 : (int)StringToInteger(resolution);
         return days * 86400;
      }
      if (resolution == "W" || suffix == "W")
      {
         int weeks = resolution == "W" ? 1 : (int)StringToInteger(resolution);
         return weeks * 604800;
      }
      if (resolution == "M" || suffix == "M")
      {
         int months = resolution == "M" ? 1 : (int)StringToInteger(resolution);
         return months * 2592000;
      }
      if (suffix == "H")
      {
         return (int)StringToInteger(resolution) * 3600;
      }
      if (suffix == "S")
      {
         return (int)StringToInteger(resolution);
      }
      int minutes = (int)StringToInteger(resolution);
      if (minutes <= 0)
      {
         return 0;
      }
      return minutes * 60;
   }

   // Pine timeframe.from_seconds: months (30d), then weeks, days, minutes, otherwise seconds.
   static string FromSeconds(int seconds)
   {
      if (seconds <= 0)
      {
         return "";
      }
      if (seconds % 2592000 == 0)
      {
         return IntegerToString(seconds / 2592000) + "M";
      }
      if (seconds % 604800 == 0)
      {
         return IntegerToString(seconds / 604800) + "W";
      }
      if (seconds % 86400 == 0)
      {
         return IntegerToString(seconds / 86400) + "D";
      }
      if (seconds % 60 == 0)
      {
         return IntegerToString(seconds / 60);
      }
      return IntegerToString(seconds) + "S";
   }
   
   static int Multiplier()
   {
      if (_Period == PERIOD_M1) { return 1; }
      if (_Period == PERIOD_M5) { return 5; }
      if (_Period == PERIOD_M15) { return 15; }
      if (_Period == PERIOD_M30) { return 30; }
      if (_Period == PERIOD_H1) { return 1; }
      if (_Period == PERIOD_H4) { return 4; }
      if (_Period == PERIOD_D1) { return 1; }
      if (_Period == PERIOD_W1) { return 1; }
      if (_Period == PERIOD_MN1) { return 1; }
      return 1;
   }
   
   static bool Change(string timeframe, int pos)
   {
      int bars = iBars(_Symbol, _Period);
      if (bars <= pos + 1)
      {
         return true;
      }
      datetime currentBar = iTime(_Symbol, _Period, pos);
      datetime prevBar = iTime(_Symbol, _Period, pos + 1);
      ENUM_TIMEFRAMES tf = GetTimeframe(timeframe);
      int intervalSec = InSeconds(timeframe);
      int tfSec = (int)PeriodSeconds(tf);
      // "2D"/"2W"/"3M" have no native MT period; bucket the nearest D/W/M bar times.
      if (intervalSec > 0 && tfSec > 0 && intervalSec > tfSec)
      {
         datetime t0 = iTime(_Symbol, tf, iBarShift(_Symbol, tf, currentBar));
         datetime t1 = iTime(_Symbol, tf, iBarShift(_Symbol, tf, prevBar));
         if (t0 > 0 && t1 > 0)
         {
            return ((long)t0 / intervalSec) != ((long)t1 / intervalSec);
         }
      }
      return iBarShift(_Symbol, tf, currentBar) != iBarShift(_Symbol, tf, prevBar);
   }
   
   static bool IsDWM()
   {
      switch (_Period)
      {
         case PERIOD_D1:
         case PERIOD_W1:
         case PERIOD_MN1:
            return true;
      }
      return false;
   }

   static int Interval()
   {
      switch (_Period)
      {
         case PERIOD_M1:
         case PERIOD_H1:
         case PERIOD_D1:
         case PERIOD_W1:
         case PERIOD_MN1:
            return 1;
         case PERIOD_M5:
            return 5;
         case PERIOD_M15:
            return 15;
         case PERIOD_M30:
            return 30;
         case PERIOD_H4:
            return 4;
      }
      return INT_MIN;
   }

   static bool IsIntraday()
   {
      return ~IsDWM();
   }
   
   static string ToString(ENUM_TIMEFRAMES resolution)
   {
      switch (resolution)
      {
         case PERIOD_M1:
            return "1";
         case PERIOD_M5:
            return "5";
         case PERIOD_M15:
            return "15";
         case PERIOD_M30:
            return "30";
         case PERIOD_H1:
            return "1H";
         case PERIOD_H2:
            return "2H";
         case PERIOD_H3:
            return "3H";
         case PERIOD_H4:
            return "4H";
         case PERIOD_H6:
            return "6H";
         case PERIOD_H8:
            return "8H";
         case PERIOD_H12:
            return "12H";
         case PERIOD_D1:
            return "D";
         case PERIOD_W1:
            return "W";
         case PERIOD_MN1:
            return "M";
         
      }
      return "";
   }
   
   static ENUM_TIMEFRAMES GetTimeframe(string resolution)
   {
      if (resolution == "D" || resolution == "1D") { return PERIOD_D1; }
      if (resolution == "W" || resolution == "1W") { return PERIOD_W1; }
      if (resolution == "M" || resolution == "1M") { return PERIOD_MN1; }
      string suffix = LastChar(resolution);
      if (suffix == "H")
      {
         return MinutesToTimeframe((int)StringToInteger(resolution) * 60);
      }
      // FromSeconds(172800) emits "2D"; MT has no PERIOD_D2, so use the D/W/M base.
      if (suffix == "D")
      {
         return PERIOD_D1;
      }
      if (suffix == "W")
      {
         return PERIOD_W1;
      }
      if (suffix == "M")
      {
         return PERIOD_MN1;
      }
      if (suffix == "S")
      {
         return PERIOD_CURRENT;
      }
      return MinutesToTimeframe((int)StringToInteger(resolution));
   }

private:
   static string LastChar(string resolution)
   {
      int len = StringLen(resolution);
      if (len <= 0)
      {
         return "";
      }
      return StringSubstr(resolution, len - 1, 1);
   }

   static ENUM_TIMEFRAMES MinutesToTimeframe(int minutes)
   {
      switch (minutes)
      {
         case 1: return PERIOD_M1;
         case 2: return PERIOD_M2;
         case 3: return PERIOD_M3;
         case 4: return PERIOD_M4;
         case 5: return PERIOD_M5;
         case 6: return PERIOD_M6;
         case 10: return PERIOD_M10;
         case 12: return PERIOD_M12;
         case 15: return PERIOD_M15;
         case 20: return PERIOD_M20;
         case 30: return PERIOD_M30;
         case 60: return PERIOD_H1;
         case 120: return PERIOD_H2;
         case 180: return PERIOD_H3;
         case 240: return PERIOD_H4;
         case 360: return PERIOD_H6;
         case 480: return PERIOD_H8;
         case 720: return PERIOD_H12;
      }
      return PERIOD_CURRENT;
   }
};