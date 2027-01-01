# 15 — Chart object audit and cleanup

**Use when:** the chart looks wrong — orphan rectangles, boxes left behind by a closed idea, two shapes with the same name, geometry that does not match the recorded entry/SL/TP — or after anyone has dragged, deleted or re-created objects by hand.

**What it does:** reconciles `State/chart_objects.json` against the objects that actually exist on the chart, and against `opportunities.json`. It repairs only objects that carry the `FI` prefix. Anything else on the chart belongs to you or another program and is reported, never touched.

**Expect:** three lists — registry-only (object gone), chart-only (unregistered), and mismatched (geometry/status). Plus a final object count against `global.chart.max_owned_objects`.

---

```
TASK: chart audit | SYMBOL: XAUUSD | READ_ONLY: false

Reconcile the owned chart objects with the registry and the opportunity store.
Do not analyse the market. Do not create, modify or promote any opportunity.
Do not compute entry, SL or TP prices — only compare existing ones.

Read:
- Prompts/00_system/visualization_policy.md, Prompts/00_system/output_contract.md
- Config/global.json (chart block), Config/chart_style.json
- Symbols/XAUUSD/profile.json
- Symbols/XAUUSD/State/chart_objects.json, opportunities.json, current.json

Then read the chart: its current symbol, its current timeframe, and every object on it.

Produce these lists:
A. Registry-only — an entry in chart_objects.json whose object is not on the chart.
   Cause candidates: chart changed, terminal restarted, human deleted it.
   Action: set registry status "removed" and record the loss. Never silently re-create it.
B. Chart-only — an object with the FI prefix that has no registry entry.
   Action: report it as an orphan with its name, kind and geometry. Do not delete it;
   ask for a decision, or register it only if it unambiguously matches one active opportunity
   (same symbol, timeframe, side, and coordinates within tick_size).
C. Mismatched — a registered, live object whose geometry or status disagrees with its
   opportunity: profit region on the wrong side of entry, two loss regions and no profit region,
   missing entry line, more or fewer than two visual areas, coordinates not snapped to tick_size,
   or a live object for an opportunity that is no longer "active".
   Action: fix coordinates in place, keeping the object name. If the opportunity is closed,
   delete or archive per visualization_policy.md §5 and update the registry status.
D. Forbidden visuals — any object set that exists for a watch[] item, for a NO_TRADE decision,
   or for an opportunity with no stop-loss or take-profit.
   Action: remove it (it must never have been drawn) and record the violation.
E. Chart context — current chart timeframe vs profile.chart.chart_timeframe.
   If they differ: record chart_tf_mismatch and draw nothing. Do not silently draw on another
   timeframe and do not switch the chart yourself; state what the human must change.
F. Volume — owned object count vs global.chart.max_owned_objects. If over: archive the oldest
   inactive sets first, then the oldest active ones, and list what was archived.

Rules:
- Only objects whose name starts with chart_style.object_prefix ("FI") may be created,
  modified or deleted. Everything else is untouchable and is only listed.
- Never create a duplicate name. Never delete a registered object whose opportunity is still
  active without stating why.
- No new opportunity, no entry proposal, no order, no position change.
- One symbol only.

Write: State/chart_objects.json (atomic rewrite, validates against
Schemas/chart_objects.schema.json) and one journal record: type "cycle_summary",
decision "chart_maintenance", payload with the cycle_summary keys of
Prompts/00_system/history_policy.md §3 (modules_run: [], net_bias: "unknown",
state_files_written) plus {registry_only, chart_only, mismatched, forbidden, archived, removed,
owned_count}. No report file, no opportunity change.

Report: the five lists (or "none" each), the object count before/after, and one line:
CHART_CONSISTENT / CHART_REPAIRED / CHART_NEEDS_HUMAN.
```

## Edit before sending

- Symbol only.
- If the chart was switched to another timeframe or another symbol, say so explicitly in the message — the reconciliation depends on knowing what the chart actually shows.
- `CHART_NEEDS_HUMAN` is expected whenever an orphan object cannot be attributed. It is safer to leave one orphan alone than to delete someone else's drawing.
