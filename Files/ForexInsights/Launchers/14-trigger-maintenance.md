# 14 — Trigger maintenance (hygiene, cap, minimum set)

**Use when:** `triggers.json` has grown noisy — more than a handful of `pending` items, duplicates covering the same level, triggers that can no longer fire, or you want the minimum coverage set enforced before a quiet period. Launcher 03 *evaluates*; this one *repairs*.

**What it does:** applies `scheduling_policy.md §5` (deduplication, acceptance, expiry, cap) and `§6` (required minimum set) without any market analysis. No opportunities, no visuals, no prices.

**Expect:** a before/after table of every trigger, plus `PENDING_BEFORE` / `PENDING_AFTER`. Nothing fires and nothing is consumed — a fired trigger stays `fired` until a full cycle records it.

---

```
TASK: trigger_check (maintenance pass) | SYMBOL: XAUUSD | MAINTENANCE: true

Execute the maintenance rules of Prompts/20_tasks/trigger_check.md §4 and the
deduplication / acceptance rules of Prompts/00_system/scheduling_policy.md §5 and §6.
Do not analyse the market. Do not create, modify or promote any opportunity.

Read only:
- Prompts/00_system/scheduling_policy.md, Prompts/00_system/degradation_policy.md
- Prompts/20_tasks/trigger_check.md
- Config/global.json, Config/timeframes.json
- Symbols/XAUUSD/profile.json
- Symbols/XAUUSD/State/triggers.json
- Symbols/XAUUSD/State/current.json  (invalidation levels, news risk_windows, as_of only)

Do, in this order:
1. Evaluate every pending trigger against closed candles and current UTC.
   Report fired ones with the evaluation detail. Do NOT consume or archive them.
   A forming candle never fires price_cross_close; a thin print never fires price_touch.
   A trigger that cannot be evaluated stays pending and is reported as "unevaluable: <reason>".
2. Expire every trigger past expires_at -> status "expired".
3. Cancel triggers whose rationale no longer exists in current.json (level gone, event gone,
   invalidation level redefined) -> status "cancelled".
4. Deduplicate: two pending triggers with the same (type, symbol, timeframe, level within
   tick_size, direction) -> keep the older, set the newer to "superseded".
5. Enforce the cap: at most 12 pending. Drop the least protective first; name every dropped one.
6. Ensure the required minimum set of §6, proposing only what is missing:
   - one datetime trigger before the next session open
   - one structure_break trigger per invalidation level in current.json
   - one news_event trigger per high-importance event inside the risk window
   news_event may only be proposed if calendar_status is "ok"; otherwise say so and leave
   the datetime fallback in place.
7. Allocate new ids from next_trigger_seq, monotonically. Never reuse an id.

Rules:
- Never delete a trigger. Statuses change; the objects stay.
- Never lower expires_at, never widen a level, never "fix" a trigger you think was wrong —
  report it instead.
- No entry, SL or TP prices anywhere in this output.
- One symbol only.

Write: State/triggers.json (atomic rewrite, validates against Schemas/trigger.schema.json) and
one journal record: type "cycle_summary", decision "trigger_maintenance", payload carrying the
keys Prompts/00_system/history_policy.md §3 requires for cycle_summary
(modules_run: [], net_bias: "unknown", state_files_written) plus
{evaluated, fired, expired, cancelled, superseded, dropped, added, pending_before, pending_after}.
Free text only under a key ending in _note. No report file, no chart change.

Report: one table — id | type | timeframe | when/level | old status | new status | reason.
Then: PENDING_BEFORE: <n> / PENDING_AFTER: <n> / DROPPED: <ids or none>.
```

## Edit before sending

- Symbol only.
- Run this before a weekend, a holiday, or any period when you will not run 02 for a while — the minimum set is what protects you against a silent gap in coverage.
- If the same trigger keeps getting proposed and dropped, the cause is in `current.json`, not in the triggers: fix the state with launcher 05 or 07 first.
