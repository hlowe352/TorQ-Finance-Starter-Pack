/ live trading engine: trades the tickerplant's trades and quotes with the plugins appconfig/settings/engine.q chooses,
/ and publishes its orders and executions to the tickerplant
/ at start it loads the state it saved at the last end of day and replays today's tickerplant log through the same
/ code before going live, so its positions and strategy state are what an uninterrupted run would hold;
/ it publishes only what it does live: a restarted engine published its replayed orders and executions before, and a new one did not make them live

system"l ",getenv[`KDBAPPCODE],"/trading/load.q";

\d .eng

config:@[value;`config;()!()];
params:@[value;`params;()!()];
statedir:@[value;`statedir;hsym`$getenv[`TORQDATAHOME],"/engine/",string .proc.procname];
live:0b;

emit:{[t;d]
  if[not live;:()];
  if[null h:.servers.gethandlebytype[`segmentedtickerplant;`any];:.lg.w[`emit;"no tickerplant to publish ",string[t]," to"]];
  neg[h](".u.upd";t;enlist each (d`sym;.proc.procname),1_value d)}

/ the latest end of day state saved, which a replay of today's log continues from
restorestate:{[]
  if[not count f:asc key statedir;:.lg.o[`restore;"no saved state in ",(1_string statedir),": starting flat"]];
  loadstate ` sv statedir,last f;
  .lg.o[`restore;"restored the state saved at the end of ",string last f]}

subscribe:{[]
  if[not count s:.sub.getsubscriptionhandles[`segmentedtickerplant;();()!()];:.lg.e[`subscribe;"no tickerplant to subscribe to"]];
  .sub.subscribe[`trade`quote;`;1b;1b;first s];
  live::1b;
  .lg.o[`subscribe;"replayed today's log and went live: ",string[count orders]," orders, ",string[count executions]," executions so far"]}

\d .

upd:.eng.upd;
endofperiod:{[currp;nextp;data]};
endofday:{[d;data]
  .eng.savestate ` sv .eng.statedir,`$string d;
  .eng.orders:0#.eng.orders;
  .eng.executions:0#.eng.executions;
  .lg.o[`endofday;"saved the state at the end of ",string d]};

.eng.init[.eng.config;.eng.params];
.eng.restorestate[];
.servers.startupdepcycles[`segmentedtickerplant;10;0W];
.eng.subscribe[];
