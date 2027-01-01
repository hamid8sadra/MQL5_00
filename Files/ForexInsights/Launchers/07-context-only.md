# 07 — Context (higher timeframe) only

**Use when:** the higher-timeframe picture may have shifted (new daily close, structure break) and you want that refreshed before any entry work.

**What it does:** executes `context_timeframe` only. Refreshes direction, regime, zones, swings, volatility and invalidation on `{CONTEXT_TF}`.

**Expect:** `direction`, `regime`, zones with a stated basis, and explicit invalidation levels. No entry prices.

---

```
TASK: context | SYMBOL: XAUUSD | REASON: manual request

Execute Prompts/10_modules/context_timeframe.md only.

Read: Config/global.json, Config/timeframes.json → Symbols/XAUUSD/profile.json
→ Prompts/00_system/core.md, output_contract.md, degradation_policy.md, scheduling_policy.md
→ Symbols/XAUUSD/State/current.json (context block)
→ Symbols/XAUUSD/Journal/{YYYY-MM}.jsonl (last context record only)

Values: {CONTEXT_TF}=D1.
Require at least Config/timeframes.json bars_required.context closed D1 bars and never fewer
than analysis.min_bars_required. If the sample is short: data_status = "unavailable", BLOCKED.

Produce:
1. Direction: bullish / bearish / range / unknown, with the structural argument.
2. Regime: trend / range / breakout / transition / unknown, and where price sits inside it.
3. Support and resistance zones (max 4 per side): low, high, and the factual basis for each.
4. Latest confirmed swing high and swing low, with price and formation date.
5. Structural levels whose break would change the regime.
6. Volatility: level, last closed bar range in price units AND in ticks (range / tick_size).
7. Invalidation: the price and close condition that would falsify the stated direction.
8. Change vs the previous context record: what re-tested true, what changed and why.

No entry, SL, TP, position size or opportunity anywhere in the output.
No rectangle, no chart object.
Closed candles only. No invented levels.

Write: current.json context block, one context record, one report. Append to the journal.
```

## Edit before sending

- Symbol and `{CONTEXT_TF}`.
- Run this after a `structure_break` trigger fired, before launcher 02.
