/ publish live trades and best bid/offer from the Coinbase Exchange websocket feed to the tickerplant
/ settings: appconfig/settings/coinbasefeed1.q (by procname: the proctype is feed)
/ the tickerplant stamps each row with its own time, so time is when the row reached it, not Coinbase's match time
/ quotes come from the ticker channel, which Coinbase sends on each match, not on every change of the best bid/offer

\d .coinbase

ws:0Ni

/- Coinbase product id (BTC-USD) to the published sym (BTCUSD)
tosym:{`$x except "-"}

/- a match message's side is the resting (maker) order's, so the trade's aggressor took the other side
takerside:`buy`sell!`sell`buy

/- rows in the column order of database.q, after the time column the tickerplant adds
trade:{[m] (tosym m`product_id;"F"$m`price;"F"$m`size;0b;" ";ex;takerside`$m`side)}
quote:{[m] (tosym m`product_id;"F"$m`best_bid;"F"$m`best_ask;"F"$m`best_bid_size;"F"$m`best_ask_size;" ";ex;src)}

publish:{[t;row]
  if[null h:.servers.gethandlebytype[`segmentedtickerplant;`any];
    .lg.w[`publish;"no tickerplant to publish ",string[t]," to"];:()];
  neg[h](".u.upd";t;enlist each row)}

/- match and ticker carry the data; subscriptions, heartbeats and last_match (the trade before subscribing) are skipped
msg:{[x]
  m:.j.k x;
  $[`match~t:`$m`type;publish[`trade;trade m];
    `ticker~t;publish[`quote;quote m];
    `error~t;.lg.e[`msg;"Coinbase error: ",m[`message],". ",m`reason];
    ::]}

connect:{[]
  r:@[{(`$":wss://",host)"GET / HTTP/1.1\r\nHost: ",host,"\r\n\r\n"};::;{(0Ni;x)}];
  if[null first r;:.lg.e[`connect;"could not open the websocket to ",host,": ",last r]];
  ws::first r;
  neg[ws] .j.j `type`product_ids`channels!(`subscribe;products;`matches`ticker);
  .lg.o[`connect;"subscribed to ",", "sv string products];}

reconnect:{[] if[null ws;connect[]]}

\d .

/- the websocket opened here is a client connection, so its messages bypass the handlers TorQ wraps around .z.ws for incoming clients
.dotz.set[`.z.ws;{$[.z.w=.coinbase.ws;@[.coinbase.msg;y;{.lg.e[`msg;"could not publish a Coinbase message: ",x]}];x y]}value .dotz.getcommand[`.z.ws]];
.dotz.set[`.z.wc;{if[y=.coinbase.ws;.lg.w[`wc;"websocket to Coinbase closed"];.coinbase.ws:0Ni];x y}value .dotz.getcommand[`.z.wc]];

.servers.startupdepcycles[`segmentedtickerplant;10;0W];
.coinbase.connect[];
.timer.repeat[.proc.cp[];0Wp;.coinbase.retry;(`.coinbase.reconnect;`);"Reconnect to Coinbase"];
