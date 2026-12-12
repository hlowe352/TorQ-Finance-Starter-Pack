/ cap each target's notional at maxnotional, and once the run's total pnl is below -maxloss, hold no positions
\d .eng.risk.limits

defaults:`maxnotional`maxloss!(5000f;500f)

check:{[tg;p]
  if[neg[p`maxloss]>exec sum pnl from .eng.pnl[];:({x!count[x]#0f}exec sym from .eng.pos),tg*0f];
  c:p[`maxnotional]%.eng.mids key tg;
  key[tg]!neg[c]|c&value tg}
