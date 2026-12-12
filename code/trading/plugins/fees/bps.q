/ a fee of bps basis points of each fill's notional: set bps to your fee tier's taker rate
\d .eng.fees.bps

defaults:enlist[`bps]!enlist 60f

fee:{[q;px;p] abs[q]*px*p[`bps]%1e4}
