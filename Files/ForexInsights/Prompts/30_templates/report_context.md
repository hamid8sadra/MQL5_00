# Context Report — {SYMBOL} {CONTEXT_TF}

`template_version: report_context/1.0.0`

> Skeleton only. Fill each line; delete nothing. Keep the whole report under one screen.

```
RUN_ID:      {RUN_ID}
CREATED_AT:  {NOW_UTC}
SYMBOL:      {SYMBOL}
TIMEFRAME:   {CONTEXT_TF}
DATA_STATUS: ok | partial | uninitialized | unavailable
BARS_USED:   <n> closed bars (min required <m>)
```

## Data gaps

- <missing input + policy clause, or "none">

## Direction and regime

- Direction: `bullish|bearish|range|unknown` — <one-sentence structural argument>
- Regime: `trend|range|breakout|transition|unknown` — <where price sits inside it>

## Zones

- Support: <low–high (basis)>, ...
- Resistance: <low–high (basis)>, ...

## Swings

- Latest confirmed swing high: <price> (<date>)
- Latest confirmed swing low: <price> (<date>)

## Volatility

- Level: `low|normal|elevated|extreme`
- Last closed bar range: <value> (<n> ticks)

## Invalidation

- Bullish structure breaks at: <price condition on close>
- Bearish structure breaks at: <price condition on close>

## Change vs previous context

- <what was re-tested and held / what changed and why / "first recorded context">

## Evidence

- For: <bullets>
- Against: <bullets>
- Confidence: `low|medium|high`

## Next review

- Requested triggers: <type + level/time, one per line>
