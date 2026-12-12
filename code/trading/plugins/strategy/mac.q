/ moving average crossover on each sym's mid: hold notional long while the fast EMA is above the slow one by more than
/ band (a fraction of the slow EMA), notional short while it is below by more than band, and keep the position between;
/ the EMAs are time weighted (each halves its weight on an old mid every halflife), and nothing trades until warmup
\d .eng.strategy.mac

defaults:`fast`slow`band`notional`warmup!(0D00:05;0D00:30;0.001;1000f;0D00:30)

init:{[p] ([sym:`$()] t0:`timestamp$(); t:`timestamp$(); fast:`float$(); slow:`float$())}

/ move an EMA toward x by the weight that dt carries against halflife hl
towards:{[e;x;dt;hl] e+(1-2 xexp neg dt%hl)*x-e}

onquote:{[s;r;p]
  k:r`sym; t:r`time; m:0.5*r[`bid]+r`ask; e:s k;
  if[null e`t;:(s upsert (k;t;t;m;m);()!())];
  f:towards[e`fast;m;t-e`t;p`fast]; l:towards[e`slow;m;t-e`t;p`slow];
  s:s upsert (k;e`t0;t;f;l);
  if[t<e[`t0]+p`warmup;:(s;()!())];
  d:(f-l)%l;
  :(s;$[d>p`band;enlist[k]!enlist p[`notional]%m;d<neg p`band;enlist[k]!enlist neg p[`notional]%m;()!()])}

ontrade:{[s;r;p] (s;()!())}
