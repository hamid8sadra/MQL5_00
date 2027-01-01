# Task — Trigger Check

`prompt_version: trigger_check/1.0.0`

Cheap pre-flight. Decides whether a full cycle is due. Must not perform analysis.

---

## 1. Inputs

- `Symbols/{SYMBOL}/State/triggers.json`
- `Symbols/{SYMBOL}/State/current.json` (`as_of` timestamps only)
- Closed-candle prices for the timeframes named by pending triggers (no indicator computation)
- Account position count, if available
- Current UTC time

## 2. Evaluate every `pending` trigger

Apply `Prompts/00_system/scheduling_policy.md §2`. Evaluate in this order and stop at the first `fired`:

1. `manual` — a human request in this session.
2. `datetime` — `at_utc <= now`.
3. `news_event` — `now` inside `[at_utc - window_minutes, at_utc + window_minutes]`.
4. `structure_break` / `price_cross_close` — a **closed** candle beyond `level` in `direction`.
5. `price_touch` — current price within `tolerance_points` of `level`.
6. `candle_count` — `count` closed candles elapsed since `created_at`.
7. `position_change` — account state differs from `positions_snapshot` in `current.json`.

Rules:
- A forming candle never fires a `price_cross_close` trigger.
- A thin/holiday print never fires `price_touch`.
- If a trigger cannot be evaluated because its data is missing, keep it `pending`, do not fire it, and report `unevaluable` with the reason.

## 3. Outcomes

**`DUE`** — return:

```
STATUS: DUE
FIRED_TRIGGER: <id> <type> <level/at> <evaluation detail>
NEXT: run Prompts/20_tasks/full_cycle.md
```

Do not perform the analysis here. Do not clear the trigger; the cycle consumes it.

**`NOT_DUE`** — return only:

```
STATUS: NOT_DUE
NEAREST_PENDING: <id> <type> <when or level>
NEXT_EVALUATION_UTC: <timestamp>
PENDING_COUNT: <n>
```

No journal record, no report, no chart change, no state rewrite.

## 4. Maintenance allowed in this task

- Expire triggers past `expires_at` (`status: "expired"`) — this is a state write and must be journaled as a `cycle_summary` with `decision: "trigger_maintenance"`.
- Cancel triggers that are provably stale (their rationale no longer exists in `current.json`) — same journaling rule.
- Nothing else. No new triggers, no opportunity changes, no analysis.
