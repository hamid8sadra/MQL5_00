# Trading Report — {SYMBOL} {EXECUTION_TF}

`template_version: report_trading/1.0.0`

> Skeleton only. This is the run's primary human output. Lead with the decision.

```
RUN_ID:        {RUN_ID}
CREATED_AT:    {NOW_UTC}
SYMBOL:        {SYMBOL}
EXEC_TF:       {EXECUTION_TF}
CONTEXT_TF:    {CONTEXT_TF}
REFERENCE:     <last closed {EXECUTION_TF} bar time (UTC) and close>
DECISION:      OPPORTUNITY | NO_TRADE | REVIEW_ONLY
DATA_STATUS:   ok | partial | unavailable
CONFIDENCE:    low | medium | high
EXECUTION:     none | analyse_only | order_prepared | order_sent
```

## Data gaps

- <missing input + consequence, or "none">

## Existing exposure

- Positions: <n> (`source: account|unavailable`)
- Active opportunities: <n> — <id: side, entry, status>
- Actions taken on existing items: <verdict + reason, or "none">

## Environment

- `{CONTEXT_TF}` bias: <direction> / <regime> — <one clause>
- News risk: <none | window start–end, importance>
- Spread / liquidity note: <one clause>

## Decision rationale

- For: <bullets>
- Against: <bullets>

## Opportunities

| id | side | entry | SL | TP | RR | lifetime (candles) | expires (UTC) | visual |
|---|---|---|---|---|---|---|---|---|
| | BUY/SELL | | | | | {LIFETIME_CANDLES} | | object name |

If none: `NO_TRADE` plus at least two concrete reasons:

1. <reason>
2. <reason>

## Watch (not actionable, no visual)

- <condition → level → why it would change the decision>

## Hard invalidation

- The decision above becomes wrong if: <closed-candle condition>

## Next review

- Requested triggers: <type + level/time, one per line>

## Risk note

- <any assumption, thin-liquidity flag, or unresolved data gap that affects the decision>
