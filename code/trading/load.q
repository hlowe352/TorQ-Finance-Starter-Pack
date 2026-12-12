/ load the trading engine: its core, the tickerplant schema (database.q), then each plugin in plugins/<kind>/<name>.q
/ and in each directory TRADINGPLUGINS lists (colon separated, laid out the same), so custom plugins can live elsewhere

.eng.dir:getenv[`KDBAPPCODE],"/trading";
system"l ",.eng.dir,"/core.q";
.eng.schema hsym`$getenv[`TORQAPPHOME],"/database.q";

.eng.loadplugins:{[d] {[d;k] p:d,"/",string k; {system"l ",x} each (p,"/"),/:string f where (f:key hsym`$p) like "*.q"}[d] each .eng.kinds}
.eng.loadplugins each enlist[.eng.dir,"/plugins"],$[count e:getenv`TRADINGPLUGINS;":" vs e;()];
