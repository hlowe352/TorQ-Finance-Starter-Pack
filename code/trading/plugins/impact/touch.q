/ fill at the touch: the offer for a buy, the bid for a sell, whatever the size
\d .eng.impact.touch

defaults:(`$())!()

price:{[q;m;p] $[q>0;m`ask;m`bid]}
