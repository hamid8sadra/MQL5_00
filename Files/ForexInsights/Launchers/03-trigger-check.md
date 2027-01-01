# 03 — Trigger check (cheap, no analysis)

**Use when:** you want to know whether a review is due without spending a full analysis. Safe to run often.

**What it does:** executes `Prompts/20_tasks/trigger_check.md` only. Evaluates pending triggers against closed candles. Writes nothing except an optional trigger-maintenance record.

**Expect:** `STATUS: DUE` (then run launcher 02) or `STATUS: NOT_DUE` with the nearest pending trigger.

---

```
TASK: trigger_check | SYMBOL: XAUUSD

Execute Prompts/20_tasks/trigger_check.md. Do not perform any analysis.

Read only:
- Prompts/00_system/scheduling_policy.md
- Prompts/00_system/degradation_policy.md
- Prompts/20_tasks/trigger_check.md
- Symbols/XAUUSD/State/triggers.json
- Symbols/XAUUSD/State/current.json  (as_of timestamps only)

Evaluate every pending trigger with closed-candle data only.
A forming candle never fires a price_cross_close trigger.
A thin or off-session print never fires a price_touch trigger.

Return exactly one of:

STATUS: DUE
FIRED_TRIGGER: <id> <type> <level or at_utc> <evaluation detail>
NEXT: run Prompts/20_tasks/full_cycle.md

or

STATUS: NOT_DUE
NEAREST_PENDING: <id> <type> <when or level>
NEXT_EVALUATION_UTC: <timestamp>
PENDING_COUNT: <n>

Do not analyse. Do not create opportunities. Do not draw. Do not rewrite state
unless a trigger has expired, and if you do that, journal it as
cycle_summary with decision "trigger_maintenance".
```

## Edit before sending

- Symbol only.
- If the answer is `NOT_DUE` and you still want analysis, that is launcher 02 — `NOT_DUE` is correct behaviour, not an error.
