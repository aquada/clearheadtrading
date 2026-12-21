//+------------------------------------------------------------------+
//| CHT_PriceFeed.mq5                                                 |
//| Read-only MT5 Service for the week-ahead posts.                   |
//| Every InpIntervalSec seconds it writes the current bid/ask and    |
//| the last InpDays daily bars for each symbol to                    |
//| MQL5/Files/cht_prices.csv. It never opens, changes or closes      |
//| orders or positions, and it doesn't add symbols to Market Watch.  |
//|                                                                   |
//| Install: copy to MQL5/Services, compile in MetaEditor, then in    |
//| the Navigator right-click Services > CHT_PriceFeed > Add Service. |
//+------------------------------------------------------------------+
#property service
#property copyright   "Clear Head Trading"
#property version     "1.00"
#property description "Read-only: writes prices and daily bars to MQL5/Files/cht_prices.csv"

input string InpSymbols     = "GER40,US30,US100,XAUUSD.r,BRENT,XTIUSD,EURUSD,BTCUSD";
input int    InpDays        = 40;   // daily bars per symbol
input int    InpIntervalSec = 60;   // seconds between writes
input string InpFile        = "cht_prices.csv";

void OnStart()
  {
   string syms[];
   int n = StringSplit(InpSymbols, ',', syms);
   PrintFormat("CHT_PriceFeed started: %d symbols, every %d s", n, InpIntervalSec);
   while(!IsStopped())
     {
      WriteSnapshot(syms, n);
      for(int i = 0; i < InpIntervalSec && !IsStopped(); i++)
         Sleep(1000);
     }
   Print("CHT_PriceFeed stopped");
  }

void WriteSnapshot(string &syms[], const int n)
  {
   // Write to a temporary file, then swap it in, so a reader never sees half a file.
   string tmp = InpFile + ".tmp";
   int h = FileOpen(tmp, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(h == INVALID_HANDLE)
     {
      PrintFormat("CHT_PriceFeed: cannot open %s (error %d)", tmp, GetLastError());
      return;
     }
   FileWriteString(h, "# generated_gmt," + TimeToString(TimeGMT(), TIME_DATE | TIME_SECONDS) + "\n");
   FileWriteString(h, "# server_time," + TimeToString(TimeTradeServer(), TIME_DATE | TIME_SECONDS) + "\n");
   FileWriteString(h, "type,symbol,time_server,open,high,low,close,bid,ask\n");

   for(int k = 0; k < n; k++)
     {
      string s = syms[k];
      StringTrimLeft(s);
      StringTrimRight(s);
      if(s == "")
         continue;
      int d = (int)SymbolInfoInteger(s, SYMBOL_DIGITS);

      MqlTick t;
      if(SymbolInfoTick(s, t))
         FileWriteString(h, StringFormat("quote,%s,%s,,,,,%s,%s\n", s,
                         TimeToString(t.time, TIME_DATE | TIME_SECONDS),
                         DoubleToString(t.bid, d), DoubleToString(t.ask, d)));
      else
        {
         FileWriteString(h, StringFormat("missing,%s,,,,,,,\n", s));
         continue;
        }

      MqlRates r[];
      ArraySetAsSeries(r, false);   // oldest first
      int c = CopyRates(s, PERIOD_D1, 0, InpDays, r);
      for(int i = 0; i < c; i++)
         FileWriteString(h, StringFormat("bar,%s,%s,%s,%s,%s,%s,,\n", s,
                         TimeToString(r[i].time, TIME_DATE),
                         DoubleToString(r[i].open, d), DoubleToString(r[i].high, d),
                         DoubleToString(r[i].low, d), DoubleToString(r[i].close, d)));
     }
   FileClose(h);
   if(!FileMove(tmp, 0, InpFile, FILE_REWRITE))
      PrintFormat("CHT_PriceFeed: cannot replace %s (error %d)", InpFile, GetLastError());
  }
