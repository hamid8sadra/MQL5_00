# 05 — Opportunity audit (re-test what exists)

**Use when:** an opportunity is already `active` or `watch`, and you want to know whether it still deserves to exist — before considering anything new.

**What it does:** runs `position_review` plus the re-validation step of the execution module, but with `NO_NEW` in force: existing items may be updated or closed, nothing new may be created.

**Expect:** a per-item verdict (`hold`, `tighten_stop`, `take_profit_trim`, `close_invalidated`, `close_expired`, `superseded`, `unmanaged`), plus any visual updates.

---

```
TASK: opportunity audit | SYMBOL: XAUUSD | REASON: manual request | NO_NEW: true

Execute:
1. Prompts/10_modules/position_review.md
2. Steps 1-2 only of Prompts/10_modules/execution_timeframe.md (inventory and re-validation)

Do NOT create a new opportunity. Do NOT promote anything from watch[].
You may only update status, revise levels or close existing items.

Read: Prompts/00_system/history_policy.md, scheduling_policy.md, visualization_policy.md,
execution_policy.md, degradation_policy.md → Symbols/XAUUSD/profile.json →
Symbols/XAUUSD/State/current.json, opportunities.json, chart_objects.json →
Symbols/XAUUSD/Journal/{YYYY-MM}.jsonl (tail).

Evidence standard: closed H1 candles only, and closed D1 candles for the higher-timeframe bias.
If account positions are unavailable, set positions_snapshot.source = "unavailable" and say so;
do not assume flat, and do not assume the position is still open.

For every item in active[] and watch[], report one row:
| id | side | entry | SL | TP | status now | verdict | reason (one clause, tied to evidence) |

Then:
- Items whose invalidation level broke on a closed candle: close as invalidated and remove or archive the visual.
- Items past expires_at: close as expired.
- Items whose rationale is intact: keep, and state which fact re-tested true.
- Items that conflict with each other: name the conflict and which one should survive.

Write: updated opportunities.json, chart_objects.json, current.position_review,
one position_review record, one report. Append to the journal; never rewrite it.
No new opportunities, no new chart objects, no order, no position modification.
```

## Edit before sending

- Symbol and journal month.
- Add `Ticket: <number>` if you want a specific position examined in isolation.
- This launcher never closes a trade. Closing is execution and requires `execution_policy.md` conditions.
