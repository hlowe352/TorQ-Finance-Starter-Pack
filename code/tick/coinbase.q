/ publish live trades and best bid/offer from the Coinbase Exchange websocket feed to the tickerplant
/ settings: appconfig/settings/coinbasefeed1.q (by procname: the proctype is feed)
/ the tickerplant stamps each row with its own time, so time is when the row reached it, not Coinbase's match time
/ quotes come from each product's book, kept from the level2_batch channel (top 50 levels, no key needed):
/ a quote is published whenever the best bid or offer, or the size at either, changes

\d .coinbase

ws:0Ni

/- Coinbase product id (BTC-USD) to the published sym (BTCUSD)
tosym:{`$x except "-"}

/- a match message's side is the resting (maker) order's, so the trade's aggressor took the other side
takerside:`buy`sell!`sell`buy

/- rows in the column order of database.q, after the time column the tickerplant adds
trade:{[m] (tosym m`product_id;"F"$m`price;"F"$m`size;0b;" ";ex;takerside`$m`side)}

/- each product's book: sym -> price!size, from a level2 snapshot and its updates
bids:asks:(`$())!()
/- the best bid/offer each product last published: sym -> (bid;ask;bsize;asize)
top:(`$())!()

/- [price;size] string pairs to a price!size dict
levels:{(!). "F"$flip x}

/- set a book side's levels to new sizes: a size of 0 removes the level, and a later change to a price overrides an earlier one
apply:{[d;p;z] d:d,exec last z by p from ([]p;z); (where 0=d)_d}

/- publish a product's best bid/offer if it changed since it was last published
publishtop:{[s]
  b:bids s; a:asks s;
  if[0=count[b]&count a;:()];
  t:(bp;ap;b bp:max key b;a ap:min key a);
  if[t~top s;:()];
  top[s]:t;
  publish[`quote;(s;t 0;t 1;t 2;t 3;" ";ex;src)]}

onsnapshot:{[m] s:tosym m`product_id; bids[s]:levels m`bids; asks[s]:levels m`asks; publishtop s}

/- an update's changes are [side;price;size] rows
onupdate:{[m]
  if[not count c:m`changes;:()];
  c:flip c; side:`$c 0; p:"F"$c 1; z:"F"$c 2; s:tosym m`product_id;
  bids[s]:apply[bids s;p w;z w:where side=`buy];
  asks[s]:apply[asks s;p w;z w:where side=`sell];
  publishtop s}

publish:{[t;row]
  if[null h:.servers.gethandlebytype[`segmentedtickerplant;`any];
    .lg.w[`publish;"no tickerplant to publish ",string[t]," to"];:()];
  neg[h](".u.upd";t;enlist each row)}

/- match, snapshot and l2update carry the data; subscriptions, heartbeats and last_match (the trade before subscribing) are skipped
msg:{[x]
  m:.j.k x;
  $[`match~t:`$m`type;publish[`trade;trade m];
    `l2update~t;onupdate m;
    `snapshot~t;onsnapshot m;
    `error~t;.lg.e[`msg;"Coinbase error: ",m[`message],". ",m`reason];
    ::]}

connect:{[]
  r:@[{(`$":wss://",host)"GET / HTTP/1.1\r\nHost: ",host,"\r\n\r\n"};::;{(0Ni;x)}];
  if[null first r;:.lg.e[`connect;"could not open the websocket to ",host,": ",last r]];
  ws::first r;
  neg[ws] .j.j `type`product_ids`channels!(`subscribe;products;`matches`level2_batch);
  .lg.o[`connect;"subscribed to ",", "sv string products];}

reconnect:{[] if[null ws;connect[]]}

\d .

/- the websocket opened here is a client connection, so its messages bypass the handlers TorQ wraps around .z.ws for incoming clients
.dotz.set[`.z.ws;{$[.z.w=.coinbase.ws;@[.coinbase.msg;y;{.lg.e[`msg;"could not publish a Coinbase message: ",x]}];x y]}value .dotz.getcommand[`.z.ws]];
.dotz.set[`.z.wc;{if[y=.coinbase.ws;.lg.w[`wc;"websocket to Coinbase closed"];.coinbase.ws:0Ni];x y}value .dotz.getcommand[`.z.wc]];

.servers.startupdepcycles[`segmentedtickerplant;10;0W];
.coinbase.connect[];
.timer.repeat[.proc.cp[];0Wp;.coinbase.retry;(`.coinbase.reconnect;`);"Reconnect to Coinbase"];
