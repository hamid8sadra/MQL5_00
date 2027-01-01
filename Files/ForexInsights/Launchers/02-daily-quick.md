# 02 — Daily quick run

**Use when:** your routine check. `State/` already has content, so the memory does the work.

**What it does:** same cycle as 01, shorter message. Use after every change of market session, or once per day after the `{CONTEXT_TF}` close.

**Expect:** `DECISION: OPPORTUNITY`, `NO_TRADE` or `REVIEW_ONLY`. `NO_TRADE` is the healthy majority of answers.

---

```
TASK: full_cycle | SYMBOL: XAUUSD | REASON: manual request

Follow Prompts/20_tasks/full_cycle.md exactly.

Load order: Config/* → Symbols/XAUUSD/profile.json → Prompts/00_system/* →
Prompts/10_modules/* → Symbols/XAUUSD/State/*.json → Journal tail (last 5 records).

Values: {CONTEXT_TF}=D1, {EXECUTION_TF}=H1, {LIFETIME_CANDLES}=25, {MIN_RR}=2.0.

Hard rules:
- Closed candles only. Real MetaTrader data only. No invented prices, levels, events or account values.
- Do not edit anything under Prompts/, Config/ or Schemas/.
- Append to the journal; never rewrite existing records.
- If an input is missing, follow Prompts/00_system/degradation_policy.md and report the gap first.

Answer, in this order:
1. Existing exposure: any position or active opportunity, and whether it still holds.
2. Environment: D1 bias and regime, news risk window in force.
3. One line: is there an actionable opportunity right now — YES or NO.
   YES: side, entry, SL, TP, RR, expiry, invalidation.
   NO: two concrete reasons and the condition that would change it.
4. What you registered, drew, and wrote (paths).
```

## Edit before sending

- Swap `D1`/`H1` if you changed `execution_timeframe` in the profile.
- Swap the symbol.
- Do **not** add your own analysis opinions to this message — they become instructions and contaminate the run.
