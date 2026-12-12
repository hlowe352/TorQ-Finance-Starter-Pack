/ book imbalance, (bsize-asize)%(bsize+asize) at the best bid/offer, smoothed with a time weighted EMA:
/ hold notional long while it is above threshold, notional short while below -threshold, and flat between
\d .eng.strategy.imbalance

defaults:`halflife`threshold`notional!(0D00:00:05;0.3;1000f)

init:{[p] ([sym:`$()] t:`timestamp$(); imb:`float$())}

onquote:{[s;r;p]
  k:r`sym; t:r`time; x:(r[`bsize]-r`asize)%r[`bsize]+r`asize; e:s k;
  i:$[null e`t;x;e[`imb]+(1-2 xexp neg (t-e`t)%p`halflife)*x-e`imb];
  s:s upsert (k;t;i);
  m:0.5*r[`bid]+r`ask;
  :(s;enlist[k]!enlist $[i>p`threshold;p[`notional]%m;i<neg p`threshold;neg p[`notional]%m;0f])}

ontrade:{[s;r;p] (s;()!())}
