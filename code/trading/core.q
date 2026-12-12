/ trading engine core, shared by the live engine (code/processes/engine.q) and backtests (code/trading/research.q)
/ the core processes tickerplant rows one at a time, in log order, and reads the time only from them:
/ a replay of the tickerplant log therefore reproduces a live run's orders and fills exactly
/ plugins are namespaces .eng.<kind>.<name>, one per file in plugins/<kind>/<name>.q, chosen by config;
/ each has defaults, a dict of params that the run's params for that plugin name override:
/   strategy  init[p] -> state
/             onquote[state;row;p], ontrade[state;row;p] -> (state;targets): targets is a sym!qty dict of positions to hold
/   impact    price[qty;quote;p] -> the price an order of signed qty fills at, quote a dict of bid ask bsize asize
/   fees      fee[qty;price;p] -> the fee on a fill
/   risk      check[targets;p] -> the targets to trade to, within limits
/ strategies read the market and positions with book, position and pnl

\d .eng

kinds:`strategy`impact`fees`risk

/ config: which plugin of each kind, how long an order takes to reach the market, the smallest order's notional,
/ and the syms to trade (empty for all)
defaults:(kinds,`latency`minnotional`syms)!`mac`linear`bps`limits,(0D00:00:00.050;10f;`symbol$())

/ the empty tables of database.q, for messages the tickerplant logs as lists of columns
schemas:(`$())!()
schema:{[f] l:l where 0<count each l:read0 f; schemas::(`$i#'l)!value each (1+i:l?'":")_'l}

/ start a run: config overrides defaults, and params is plugin name!param overrides
init:{[cfg;prm]
  config::defaults,cfg;
  P::kinds!{[prm;k] n:config k; get[` sv `.eng,k,n,`defaults],$[n in key prm;prm n;()!()]}[prm] each kinds;
  F::`init`onquote`ontrade`price`fee`check!{get ` sv `.eng,x,config[x],y}.'flip(`strategy`strategy`strategy`impact`fees`risk;`init`onquote`ontrade`price`fee`check);
  mkt::([sym:`$()] bid:`float$(); ask:`float$(); bsize:`float$(); asize:`float$());
  pos::([sym:`$()] qty:`float$(); cash:`float$());
  pending::([] oid:`long$(); due:`timestamp$(); sym:`$(); qty:`float$());
  orders::([] time:`timestamp$(); sym:`$(); oid:`long$(); qty:`float$(); target:`float$());
  executions::([] time:`timestamp$(); sym:`$(); oid:`long$(); qty:`float$(); price:`float$(); fee:`float$(); mid:`float$());
  oid::0;
  now::0Np;
  state::F[`init] P`strategy;}

/ a tickerplant message: rows of trade or quote, as a table (published) or a list of columns (logged)
upd:{[t;x]
  if[not t in `trade`quote;:()];
  if[not 98h=type x;x:$[0>type first x;enlist;flip] cols[schemas t]!x];
  onrow[t] each x;}

onrow:{[t;r]
  if[count[u]&not r[`sym] in u:config`syms;:()];
  now::r`time;
  if[t=`quote;`.eng.mkt upsert `sym`bid`ask`bsize`asize#r];
  if[count pending;fillpending[]];
  rs:F[$[t=`quote;`onquote;`ontrade]][state;r;P`strategy];
  state::rs 0;
  if[count rs 1;totargets rs 1];}

/ order the difference between each target and the position held, counting orders not yet filled
totargets:{[tg]
  tg:F[`check][tg;P`risk];
  s:key tg;
  d:value[tg]-((s!count[s]#0f)+(exec sym!qty from 0!pos)+exec sum qty by sym from pending)s;
  w:where config[`minnotional]<=abs d*mids s;
  order'[s w;d w;value[tg]w];
  if[0D=config`latency;fillpending[]];}

order:{[s;q;tgt]
  oid+:1;
  `.eng.orders insert (now;s;oid;q;tgt);
  `.eng.pending insert (oid;now+config`latency;s;q);
  emit[`orders;`sym`evtime`oid`qty`target!(s;now;oid;q;tgt)];}

/ fill each order whose latency has passed, at the price the impact plugin gives against the latest quote
fillpending:{[]
  t:now; u:exec sym from mkt;
  if[not count p:select from pending where due<=t,sym in u;:()];
  execute each p;
  delete from `.eng.pending where oid in p`oid;}

execute:{[o]
  s:o`sym; q:o`qty; m:mkt s;
  px:F[`price][q;m;P`impact];
  f:F[`fee][q;px;P`fees];
  mid:0.5*m[`bid]+m`ask;
  `.eng.executions insert (now;s;o`oid;q;px;f;mid);
  `.eng.pos upsert (s;q+0^pos[s;`qty];(0^pos[s;`cash])-f+q*px);
  emit[`executions;`sym`evtime`oid`qty`price`fee`mid!(s;now;o`oid;q;px;f;mid)];}

/ publish an order or execution: nothing in a backtest, overridden by the live engine
emit:{[t;d]}

/ for strategies and plugins
book:{[s] mkt s}
mids:{[s] m:mkt ([]sym:s,()); 0.5*m[`bid]+m`ask}
position:{[s] 0^pos[s;`qty]}
pnl:{[] select sym,qty,cash,mid:0.5*bid+ask,pnl:cash+qty*0.5*bid+ask from pos lj mkt}

/ the state a run carries from one day to the next
statevars:`mkt`pos`pending`oid`state
savestate:{[f] f set statevars!get each ` sv/: `.eng,/:statevars}
loadstate:{[f] {(` sv `.eng,x) set y}'[key d;value d:get f];}
