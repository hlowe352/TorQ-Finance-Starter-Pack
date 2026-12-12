// Trading engine config: which plugin of each kind to use, and their params.
// Plugins are code/trading/plugins/<kind>/<name>.q; params given here override each plugin's defaults.

\d .eng
config:`strategy`impact`fees`risk`latency`minnotional!(`mac;`linear;`bps;`limits;0D00:00:00.050;10f)	// latency: time for an order to reach the market; minnotional: the smallest order
params:`mac`linear`bps`limits!(
  `fast`slow`band`notional!(0D00:05;0D00:30;0.001;1000f);	// EMA halflives, the gap between them to trade at, and the position's notional
  `eta`maxbps!0.5 20;					// spreads paid per touch size taken, and the most impact beyond the touch in bps
  enlist[`bps]!enlist 60f;					// taker fee: set your Coinbase fee tier's rate
  `maxnotional`maxloss!(5000f;500f))				// per sym position cap, and the loss at which the engine stops trading

\d .servers
CONNECTIONS:enlist `segmentedtickerplant
