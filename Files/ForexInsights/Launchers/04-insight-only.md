# 04 — Insight only (no opportunity registered)

**Use when:** you want the market read and the news, but you do **not** want the agent to create an opportunity, draw a rectangle or propose an entry.

**What it does:** runs `position_review`, `context_timeframe` and `news_intelligence`; skips the execution module entirely.

**Expect:** `DECISION: REVIEW_ONLY`, no `active[]` change, no new chart object, no entry prices anywhere in the output.

---

```
TASK: insight only | SYMBOL: XAUUSD | REASON: manual request

Execute only these modules, in this order:
1. Prompts/10_modules/position_review.md
2. Prompts/10_modules/context_timeframe.md
3. Prompts/10_modules/news_intelligence.md

Do NOT run Prompts/10_modules/execution_timeframe.md.
Do NOT create, modify or promote any opportunity.
Do NOT draw, update or delete any chart object.
Do NOT output entry, stop-loss or take-profit prices anywhere.

Read: Config/* → Symbols/XAUUSD/profile.json → Prompts/00_system/* →
the three modules above → Symbols/XAUUSD/State/current.json →
Symbols/XAUUSD/State/opportunities.json → Journal tail (last 5 records).

Values: {CONTEXT_TF}=D1. Closed candles only. Real MetaTrader data only.
No invented prices, levels, events or account values.

Everything you report must be labelled as one of:
FACT (read from data), INTERPRETATION (inferred), ASSUMPTION (used to proceed).

Deliver:
1. Data gaps, first, or "none".
2. D1 direction and regime, with the structural argument.
3. Support and resistance zones with their basis.
4. Volatility level and last closed bar range.
5. The invalidation levels that would falsify the read.
6. News: what is confirmed, what is expectation, what is speculation; risk windows with times.
7. One paragraph: what a trader should be watching, and what would make this read wrong.

Write only the context and news records plus the report. Append to the journal, never rewrite it.
```

## Edit before sending

- Symbol and `{CONTEXT_TF}`.
- This launcher is the safest way to get value without touching your opportunity history.
