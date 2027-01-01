# Scheduling Policy

`prompt_version: scheduling_policy/1.0.0`

This file is the **only** owner of review scheduling. No module may state its own next-review prose, and no state snapshot may hold a second schedule. Proposals go into `next_review_request`; the accepted set lives in `Symbols/<SYM>/State/triggers.json`.

---

## 1. Principles

- Use the **least frequent** schedule that still protects the decision. Frequent polling without a trigger is waste.
- A trigger must be evaluable from data that is actually available to a later run.
- Every trigger has an expiry. An unexpired, unfired trigger persists; it does not silently accumulate.
- Fewer, meaningful triggers are better than a dense list.

## 2. Trigger types

| `type` | Fields | Fires when |
|---|---|---|
| `datetime` | `at_utc` | wall clock (UTC) reaches `at_utc` |
| `price_cross_close` | `level`, `timeframe`, `direction` (`above`/`below`) | a **closed** candle on `timeframe` closes beyond `level` |
| `price_touch` | `level`, `tolerance_points` | price trades within tolerance of `level` |
| `candle_count` | `count`, `timeframe` | `count` closed candles since `created_at` |
| `news_event` | `event_id`, `at_utc`, `window_minutes` | within the window around a scheduled event |
| `position_change` | `scope` (`any`/`ticket`) | account positions change |
| `structure_break` | `level`, `timeframe`, `reference_record_id` | the level named as invalidation breaks on a close |
| `manual` | — | a human asks for a review |

`price_cross_close` is preferred over `price_touch`: closed-candle evaluation cannot produce a false trigger from a thin wick or an off-session print.

## 3. Trigger object

```json
{
  "id": "<SYMBOL>-TRG-<NNNN>",
  "symbol": "XAUUSD",
  "type": "price_cross_close",
  "timeframe": "H1",
  "level": 3594.00,
  "direction": "above",
  "at_utc": null,
  "count": null,
  "event_id": null,
  "window_minutes": null,
  "status": "pending | fired | expired | cancelled | superseded",
  "created_at": "2027-01-04T09:00:00Z",
  "expires_at": "2027-01-11T00:00:00Z",
  "fired_at": null,
  "source_record_id": "2027...-EXECUTION-01",
  "note": "why this trigger exists"
}
```

- Absent fields are **omitted**, not set to `null` with a special meaning. The schema only permits `null` for `at_utc`, `count`, `event_id`, `window_minutes`, `fired_at`.
- `id` is allocated from a monotonic per-symbol counter stored in `State/triggers.json → next_trigger_seq`.
- Default `expires_at`: execution triggers `+5 trading days`, context triggers `+1 context candle`, news triggers `event + 1 day`.

## 4. Status machine

```
pending ──fire──► fired ──► consumed by a run (recorded) ──► archived
   │
   ├──cancel──► cancelled
   ├──supersede──► superseded   (a newer record replaced its rationale)
   └──expire──► expired
```

- A `fired` trigger is kept until the run that consumes it writes a record referencing its `id`.
- Evaluating a trigger never mutates history; only the run's record documents the consequence.

## 5. Deduplication and acceptance

On each run:

1. Evaluate every `pending` trigger; the first fired trigger is the reason for the run.
2. Accept new `next_review_request` proposals only if no `pending` trigger already covers the same `(type, symbol, timeframe, level≈, direction)`.
3. Cancel triggers whose rationale was superseded.
4. Expire triggers past `expires_at`.
5. Keep `pending` triggers `<= 12` per symbol; drop the least protective first and note it.

## 6. Required minimum set per cycle

Every completed cycle must leave at least:

- one `datetime` trigger before the next scheduled session open (protects against a silent gap in coverage),
- one `structure_break` trigger per named invalidation level in `State/current.json`,
- one `news_event` trigger per high-importance event inside the risk window.

If a module cannot propose meaningful triggers, it must record why in its record's `_note` and leave the `datetime` fallback in place.

## 7. `NOT_DUE`

`Prompts/20_tasks/trigger_check.md` returns `NOT_DUE` when no trigger fired and none is due. In that case: no analysis, no journal record, no report, no chart change. The only permitted output is the `NOT_DUE` status plus the nearest pending trigger and its evaluation time.
