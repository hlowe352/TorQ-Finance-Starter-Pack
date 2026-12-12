/ tests for the trading engine core, its plugins and the research tools, on synthetic events
/ run from the repo root: q tests/trading/test.q -q   (exits 1 if any test fails)

`KDBAPPCODE setenv (first system"pwd"),"/code";
`TORQAPPHOME setenv first system"pwd";
`KDBTPLOG setenv tmp:first system"mktemp -d";
system"l code/trading/research.q";

fails:0;
check:{[name;ok] -1 $[ok;"PASS ";"FAIL "],name; if[not ok;fails+:1];}

/ a strategy that holds the targets set in .test.targets at each quote
.eng.strategy.script.defaults:(`$())!();
.eng.strategy.script.init:{[p] 0};
.eng.strategy.script.onquote:{[s;r;p] t:.test.targets; .test.targets:()!(); (s+1;t)};
.eng.strategy.script.ontrade:{[s;r;p] (s;()!())};
.test.targets:()!();

t0:2026.12.12D10:00:00;
q:{[t;s;b;a;bs;as] (t0+t;s;b;a;bs;as;" ";"C";`COINBASE)};
quote:{[t;s;b;a;bs;as;tg] .test.targets:tg; .eng.upd[`quote;enlist cols[.eng.schemas`quote]!q[t;s;b;a;bs;as]]};
cfg:`strategy`impact`fees`risk`latency`minnotional!(`script;`touch;`bps;`limits;0D;10f);
prm:`bps`limits!(enlist[`bps]!enlist 10f;`maxnotional`maxloss!(1e9;1e9));

/ execution at the touch with no latency, fee in bps, position and cash
.eng.init[cfg;prm];
quote[0D;`X;99f;101f;5f;5f;enlist[`X]!enlist 2f];
e:.eng.executions;
check["touch: a buy fills at the offer";(1;101f;2f)~(count e;first e`price;first e`qty)];
check["bps: the fee is bps of notional";1e-12>abs first[e`fee]-2*101*10%1e4];
check["position and cash";(2f;neg 202+first e`fee)~value .eng.pos`X];
quote[1D;`X;99f;101f;5f;5f;enlist[`X]!enlist -1f];
check["touch: a sell fills at the bid";(-3f;99f)~last[.eng.executions]`qty`price];

/ latency: an order fills at the first event at or after it reaches the market, against that event's quote
.eng.init[cfg,enlist[`latency]!enlist 0D00:00:01;prm];
quote[0D;`X;99f;101f;5f;5f;enlist[`X]!enlist 1f];
check["latency: no fill before the order arrives";0=count .eng.executions];
quote[0D00:00:00.5;`X;99f;101f;5f;5f;enlist[`X]!enlist 1f];
check["latency: an order not yet filled counts toward the position";1=count .eng.orders];
quote[0D00:00:01;`X;100f;102f;5f;5f;()!()];
check["latency: fills at the quote when it arrives";(1;102f;t0+0D00:00:01)~(count .eng.executions;first .eng.executions`price;first .eng.executions`time)];

/ linear impact: the touch plus eta spreads per touch size taken
.eng.init[cfg,enlist[`impact]!enlist`linear;prm,enlist[`linear]!enlist `eta`maxbps!(0.5;1e9)];
quote[0D;`X;99f;101f;4f;2f;enlist[`X]!enlist 3f];
quote[1D;`X;99f;101f;4f;2f;enlist[`X]!enlist 1f];
check["linear: buy pays the offer plus 0.5*spread*qty/asize";(101+0.5*2*3%2)=first .eng.executions`price];
check["linear: sell receives the bid less 0.5*spread*qty/bsize";(99-0.5*2*2%4)=last .eng.executions`price];
.eng.init[cfg,enlist[`impact]!enlist`linear;prm,enlist[`linear]!enlist `eta`maxbps!0.5 20];
quote[0D;`X;99f;101f;4f;0.01;enlist[`X]!enlist 3f];
check["linear: impact capped at maxbps of the touch";(101*1+20%1e4)=first .eng.executions`price];

/ minnotional: no order smaller than it
.eng.init[cfg;prm];
quote[0D;`X;99f;101f;5f;5f;enlist[`X]!enlist 0.05f];
check["minnotional: no order below it";0=count .eng.orders];

/ risk: targets capped at maxnotional; below -maxloss, flatten and stop
.eng.init[cfg;prm,enlist[`limits]!enlist `maxnotional`maxloss!(500f;1e9)];
quote[0D;`X;99f;101f;5f;5f;enlist[`X]!enlist 10f];
check["limits: target capped at maxnotional over the mid";5f=.eng.position`X];
.eng.init[cfg;prm,enlist[`limits]!enlist `maxnotional`maxloss!(1e9;50f)];
quote[0D;`X;99f;101f;5f;5f;enlist[`X]!enlist 10f];
quote[1D;`X;89f;91f;5f;5f;enlist[`X]!enlist 10f];
check["limits: flattens once the loss passes maxloss";0f=.eng.position`X];
quote[2D;`X;89f;91f;5f;5f;enlist[`X]!enlist 10f];
check["limits: stays flat";0f=.eng.position`X];

/ the mac strategy on a rising then falling market, and the same events as a table, as logged columns and split across a saved day
.test.rows:{[n] flip cols[.eng.schemas`quote]!flip {q[x*0D00:00:10;`Y;m-0.5;0.5+m:100+10*sin x%50;1f;1f]} each til n} 1000;
mcfg:`strategy`impact`fees`risk`latency`minnotional!(`mac;`linear;`bps;`limits;0D00:00:00.05;10f);
mprm:enlist[`mac]!enlist `fast`slow`band`notional`warmup!(0D00:02;0D00:10;0.001;1000f;0D00:10);
.eng.init[mcfg;mprm]; .eng.upd[`quote;.test.rows]; whole:.eng.executions;
check["mac: trades both ways";all 01b in 0<whole`qty];
.eng.init[mcfg;mprm]; {.eng.upd[`quote;value flip enlist x]} each .test.rows; logged:.eng.executions;
check["upd: a table and logged columns give the same executions";whole~logged];
.eng.init[mcfg;mprm]; .eng.upd[`quote;500#.test.rows]; day1:.eng.executions; .eng.savestate f:`$":",tmp,"/state";
.eng.init[mcfg;mprm]; .eng.loadstate f; .eng.upd[`quote;500_.test.rows];
check["savestate: a run split across a saved day matches an unbroken one";whole~day1,.eng.executions];

/ research: a backtest over a tickerplant log matches running the same rows through the engine directly
d:`date$t0; dir:tmp,"/stp1_",string d; system"mkdir -p ",dir;
lf:hsym`$dir,"/stp1_periodic20261212100000"; lf set (); h:hopen lf;
{h enlist (`upd;`quote;value flip enlist x)} each .test.rows;
h enlist (`upd;`trade;(t0;`Y;100f;1f;0b;" ";"C";`buy));
hclose h;
.res.events d;
check["events: every logged row loaded in order";(1001;`quote)~(count .res.ot;first .res.ot)];
r:.res.backtest[mcfg;mprm];
check["backtest: the executions of a direct run";whole~r`executions];
check["backtest: stats";all `pnl`sharpe`maxdrawdown in key r`stats];
s:.res.sweep[mcfg;mprm;enlist[(`mac;`fast)]!enlist 0D00:01 0D00:02];
check["sweep: a row per combination, the matching one equal to the backtest";(2;r[`stats]`pnl)~(count s;last s`pnl)];
m:.res.markout[r;0D00:00:10 0D00:01];
check["markout: a value per horizon";2=count m];

-1 $[fails;string[fails]," failed";"all passed"];
exit 0<fails
