/ research tools for the trading engine, in a plain q session with setenv.sh's environment:
/   q ${KDBAPPCODE}/trading/research.q
/ backtests replay the tickerplant's logs through the engine's core, so they make the decisions the live engine made;
/ market statistics and signal tests query the HDB
/ .res.events dates                     load the trade and quote events in the logs for dates
/ .res.backtest[cfg;prm]                run the engine over the loaded events: orders, executions, positions, equity, stats
/ .res.sweep[cfg;prm;grid]              stats for every combination of the params in grid, e.g.
/                                         .res.sweep[()!();()!();((`mac;`fast);(`mac;`slow))!(0D00:01 0D00:05;0D00:15 0D00:30)]
/ .res.markout[r;horizons]              how the mid moved after a backtest's executions
/ .res.hdb[]                            load the HDB, for:
/ .res.calibrate dates                  spreads, touch sizes, volatility and trading by sym
/ .res.ic[dates;signal;horizon]         how well a signal of quote rows (.res.signals) predicts the mid's return over horizon

system"l ",getenv[`KDBAPPCODE],"/trading/load.q";

\d .res

stp:`stp1                  / the tickerplant's procname, which names its log directories
interval:0D00:01           / the equity curve's sampling interval

/ the tickerplant's periodic logs for a date, in order
logs:{[d] dir:` sv hsym[`$getenv`KDBTPLOG],`$string[stp],"_",string d; ` sv/: dir,/:asc f where (f:key dir) like "*_periodic*"}

/ the loaded events: rows of trade and quote, and the order they reached the tickerplant as (table;row index) pairs
ev:`trade`quote!.eng.schemas`trade`quote
ot:`$()
oi:`long$()

/ a logged message's rows, appended to the loaded events
logged:{[t;x]
  if[not t in `trade`quote;:()];
  if[not 98h=type x;x:$[0>type first x;enlist;flip] cols[.eng.schemas t]!x];
  ot,:count[x]#t; oi,:count[ev t]+til count x; ev[t],:x;}

events:{[dates]
  ev::`trade`quote!.eng.schemas`trade`quote; ot::`$(); oi::`long$();
  @[`.;`upd;:;logged];
  {-11!(first -11!(-2;x);x)} each raze logs each dates,();
  -1 "loaded ",string[count ot]," events: ",string[count ev`trade]," trades, ",string[count ev`quote]," quotes";}

/ run the engine over the loaded events, as one run from the first: cfg and prm as for .eng.init
run:{[cfg;prm]
  .eng.init[cfg;prm];
  {[t;i] .eng.onrow[t;ev[t] i]}'[ot;oi];
  `orders`executions`positions!(.eng.orders;.eng.executions;.eng.pnl[])}

/ pnl over time: each sym's position and cash from its executions, marked at the mid, sampled every interval and at the last event
equity:{[x]
  q:ev`quote;
  t:asc distinct (first[q`time]+interval*til 1+floor(last[q`time]-first q`time)%interval),last q`time;
  if[not count e:x`executions;:([]time:t;pnl:count[t]#0f)];
  g:`sym`time xasc ([]sym:distinct e`sym) cross ([]time:t);
  g:aj[`sym`time;g;`sym`time xasc select sym,time,p,c from update p:sums qty,c:sums neg fee+qty*price by sym from e];
  g:aj[`sym`time;g;`sym`time xasc select sym,time,mid:0.5*bid+ask from q];
  0!select pnl:sum (0^c)+(0^p)*mid by time from g}

stats:{[x]
  e:x`executions; p:x[`equity]`pnl; d:1_deltas p; n:sum abs e[`qty]*e`mid;
  `pnl`executions`notional`fees`costbps`sharpe`maxdrawdown!(
    last p;count e;n;sum e`fee;1e4*(sum e[`qty]*e[`price]-e`mid)%n;
    (avg[d]%dev d)*sqrt (365*1D)%interval;max (maxs p)-p)}

backtest:{[cfg;prm] r:run[cfg;prm]; r[`equity]:equity r; r,enlist[`stats]!enlist stats r}

/ grid: (plugin name;param)!values; params missing from grid keep prm's value or the plugin's default
sweep:{[cfg;prm;grid]
  ps:key grid;
  combos:{x cross y}/[enlist each first value grid;1_value grid];
  prm:prm,{x!count[x]#enlist(`$())!()}(distinct ps[;0]) except key prm;
  {[cfg;prm;ps;v] ((`$"_" sv/: string ps)!v),stats backtest[cfg;{.[x;y;:;z]}/[prm;ps;v]]}[cfg;prm;ps] each combos}

/ for each horizon, the mid's average move after executions in their direction, in bps of the price paid:
/ positive means the market moved the way the engine traded
markout:{[r;horizons]
  e:r`executions; q:`sym`time xasc select sym,time,mid:0.5*bid+ask from ev`quote;
  ([]horizon:horizons;bps:{[e;q;h] 1e4*avg signum[e`qty]*(aj[`sym`time;select sym,time:time+h from e;q][`mid]-e`price)%e`price}[e;q] each horizons)}

/ signals: functions of a table of quote rows, giving a value per row
signals:`imbalance`spreadbps!({(x[`bsize]-x`asize)%x[`bsize]+x`asize};{1e4*(x[`ask]-x`bid)%0.5*x[`bid]+x`ask})

\d .

/ HDB queries: defined in the root namespace, where the HDB's tables are
.res.hdb:{[] system"l ",getenv`KDBHDB}

.res.calibrate:{[dates]
  q:select spreadbps:avg 1e4*(ask-bid)%0.5*bid+ask,touchsize:avg 0.5*bsize+asize,quotes:count i by sym from quote where date in dates;
  v:select vol1mbps:1e4*dev 1_deltas log mid by sym from select mid:last 0.5*bid+ask by sym,date,0D00:01 xbar time from quote where date in dates;
  t:select trades:count i,avgsize:avg size,notional:sum size*price by sym from trade where date in dates;
  q lj v lj t}

.res.ic:{[dates;signal;horizon]
  q:`sym`time xasc select sym,time,bid,ask,bsize,asize,mid:0.5*bid+ask from quote where date in dates;
  q:update s:signal q,f:aj[`sym`time;select sym,time:time+horizon from q;select sym,time,f:mid from q]`f from q;
  select ic:s cor log f%mid,n:count i by sym from q where not null s,not null f}
