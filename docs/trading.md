Trading Engine
==============

The engine trades the tickerplant's trades and quotes (from the Coinbase feed, `coinbasefeed1`) with pluggable
strategy, impact, fee and risk models. It simulates its own executions against the quotes, so it paper trades: it
places no real orders. Live runs and backtests share one core (`code/trading/core.q`), so a backtest makes the same
decisions the live engine made.

How live and backtest stay identical
------------------------------------

- The tickerplant logs every table to one file per hour, in arrival order (`multilog:` `` `periodic ``), and
  publishes each message as it arrives (`batchmode:` `` `immediate ``), so subscribers see the logged order.
- The core handles one row at a time, in that order, and takes the time only from the rows: an order placed at a
  row's time reaches the market `latency` later, and fills at the first row at or after then.
- At start, the live engine loads the state it saved at the last end of day and replays today's log through the
  core before going live. It publishes only what it does live, to the `orders` and `executions` tables.
- A backtest replays the same logs through the same core.

Running it
----------

Start `engine1` (off by default in `process.csv`). Choose its plugins and their params in
`appconfig/settings/engine.q`; settings named after a procname (`appconfig/settings/engine2.q`) configure a second
engine with its own row in `process.csv`. Each engine saves its state under `$TORQDATAHOME/engine/<procname>`.

Plugins
-------

Each plugin is a namespace `.eng.<kind>.<name>` in `code/trading/plugins/<kind>/<name>.q`, with `defaults` (its
params, which the settings override) and its functions:

| kind     | functions                                         | included                                       |
|----------|---------------------------------------------------|------------------------------------------------|
| strategy | `init[p]`, `onquote[state;row;p]`, `ontrade[...]` | `mac` (EMA crossover), `imbalance` (book imbalance) |
| impact   | `price[qty;quote;p]`                              | `touch`, `linear` (capped at `maxbps`)          |
| fees     | `fee[qty;price;p]`                                | `bps`                                          |
| risk     | `check[targets;p]`                                | `limits` (notional cap, stop loss)             |

A strategy returns its new state and a `sym!qty` dict of positions to hold; the core orders the difference from
what it holds, ignoring orders under `minnotional`. Strategies read the market and positions with `.eng.book`,
`.eng.mids`, `.eng.position` and `.eng.pnl`. Plugins in the directories listed in `TRADINGPLUGINS` (colon
separated, laid out as `<kind>/<name>.q`) load too, so custom plugins can live outside this repo.

Research
--------

Start a research session with `setenv.sh`'s environment: `q ${KDBAPPCODE}/trading/research.q`.

```q
.res.events 2026.12.12                                      / load a day's trades and quotes from the tickerplant log
r:.res.backtest[`strategy`impact!`imbalance`touch;()!()]    / orders, executions, positions, equity and stats
r`stats
.res.markout[r;0D00:00:01 0D00:00:10 0D00:01]               / the mid's move after executions, in bps
.res.sweep[()!();()!();((`mac;`fast);(`mac;`slow))!(0D00:01 0D00:05;0D00:15 0D00:30)]

.res.hdb[]                                                  / load the HDB, for:
.res.calibrate 2026.12.11                                   / spreads, touch sizes, volatility, volumes by sym
.res.ic[2026.12.11;.res.signals`imbalance;0D00:00:10]       / a signal's correlation with the mid's next return
```

Backtests need the periodic logs, so they cover days logged since the tickerplant switched to them.
Tests: `q tests/trading/test.q -q` from the repo root.
