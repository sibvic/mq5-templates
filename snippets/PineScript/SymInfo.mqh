// syminfo.* functions from Pine Script
// v1.4

class SymInfo
{
public:
   static double Mintick(string symbol)
   {
      double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
      int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
      int mult = digits == 3 || digits == 5 ? 10 : 1;
      return point * mult;
   }

   // MetaTrader has no TradingView exchange prefix.
   static string Prefix()
   {
      return "";
   }
   
   static string Ticker()
   {
      return _Symbol;
   }

   static string TickerId()
   {
      return _Symbol;
   }

   // TradingView returns the futures root. MetaTrader has no separate root, so this is the symbol.
   static string Root()
   {
      return _Symbol;
   }

   // Pine syminfo.type. MetaTrader has no single type field: sector, industry,
   // profit mode, and the Market Watch folder are combined below.
   static string Type(string symbol)
   {
      long calcMode = 0;
      if (!SymbolInfoInteger(symbol, SYMBOL_TRADE_CALC_MODE, calcMode))
      {
         return "";
      }

      if (calcMode == SYMBOL_CALC_MODE_FUTURES
         || calcMode == SYMBOL_CALC_MODE_EXCH_FUTURES
         || calcMode == SYMBOL_CALC_MODE_EXCH_FUTURES_FORTS)
      {
         return "futures";
      }

      // Crypto is often calculated as Forex or CFD. Sector is authoritative; the folder covers brokers that leave it unset.
      if (SymbolInfoInteger(symbol, SYMBOL_SECTOR) == SECTOR_CURRENCY_CRYPTO || PathHas(symbol, "crypto"))
      {
         return "crypto";
      }

      if (calcMode == SYMBOL_CALC_MODE_EXCH_BONDS || calcMode == SYMBOL_CALC_MODE_EXCH_BONDS_MOEX)
      {
         return "bond";
      }

      if (calcMode == SYMBOL_CALC_MODE_EXCH_STOCKS || calcMode == SYMBOL_CALC_MODE_EXCH_STOCKS_MOEX)
      {
         long industry = SymbolInfoInteger(symbol, SYMBOL_INDUSTRY);
         if (industry == INDUSTRY_EXCHANGE_TRADED_FUND
            || industry == INDUSTRY_CLOSE_END_FUND_DEBT
            || industry == INDUSTRY_CLOSE_END_FUND_EQUITY
            || industry == INDUSTRY_CLOSE_END_FUND_FOREIGN
            || PathHas(symbol, "fund")
            || PathHas(symbol, "etf"))
         {
            return "fund";
         }
         return "stock";
      }

      if (calcMode == SYMBOL_CALC_MODE_CFDINDEX || PathHas(symbol, "index") || PathHas(symbol, "indices"))
      {
         return "index";
      }

      if (calcMode == SYMBOL_CALC_MODE_FOREX || calcMode == SYMBOL_CALC_MODE_FOREX_NO_LEVERAGE)
      {
         // Spot metals and energies often use a Forex profit mode. Pine types those as cfd.
         if (PathHas(symbol, "commodit") || PathHas(symbol, "metal") || PathHas(symbol, "energ"))
         {
            return "cfd";
         }
         return "forex";
      }

      if (calcMode == SYMBOL_CALC_MODE_CFD || calcMode == SYMBOL_CALC_MODE_CFDLEVERAGE)
      {
         return "cfd";
      }

      if (PathHas(symbol, "future"))
      {
         return "futures";
      }
      if (PathHas(symbol, "bond"))
      {
         return "bond";
      }
      if (PathHas(symbol, "fund") || PathHas(symbol, "etf"))
      {
         return "fund";
      }
      if (PathHas(symbol, "stock") || PathHas(symbol, "share") || PathHas(symbol, "equit"))
      {
         return "stock";
      }
      if (PathHas(symbol, "forex") || PathHas(symbol, "currenc"))
      {
         return "forex";
      }
      return "";
   }

   static string Timezone()
   {
      return "";
   }

private:
   // True when a Market Watch folder name, not the symbol itself, contains token.
   static bool PathHas(string symbol, string token)
   {
      string path = SymbolInfoString(symbol, SYMBOL_PATH);
      if (path == "")
      {
         return false;
      }
      StringReplace(path, "/", "\\");
      StringToLower(path);
      StringToLower(token);
      string parts[];
      int count = StringSplit(path, StringGetCharacter("\\", 0), parts);
      for (int i = 0; i < count - 1; i++)
      {
         if (StringFind(parts[i], token) >= 0)
         {
            return true;
         }
      }
      return false;
   }
};