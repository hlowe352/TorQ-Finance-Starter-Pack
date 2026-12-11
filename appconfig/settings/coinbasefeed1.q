// Coinbase Exchange feed config : Finance Starter Pack
// feed.q settings (the tickerplant connection) load first, as this process's proctype is feed

\d .coinbase
host:"ws-feed.exchange.coinbase.com"			// Coinbase Exchange websocket feed (public, no key)
products:`$("BTC-USD";"ETH-USD";"SOL-USD")		// Coinbase product ids; each publishes as its id without the dash (BTCUSD)
ex:"C"							// ex column of every trade and quote
src:`COINBASE						// src column of every quote
retry:0D00:00:10					// how often to reconnect while the websocket is down
