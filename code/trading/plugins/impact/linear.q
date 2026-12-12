/ fill at the touch plus eta spreads for each multiple of the touch's size the order takes, up to maxbps of the touch:
/ a linear stand-in for walking the book, capped as the quotes carry no depth beyond the touch
\d .eng.impact.linear

defaults:`eta`maxbps!0.5 20

price:{[q;m;p]
  b:q>0; t:$[b;m`ask;m`bid];
  t+signum[q]*(t*p[`maxbps]%1e4)&p[`eta]*(m[`ask]-m`bid)*abs[q]%$[b;m`asize;m`bsize]}
