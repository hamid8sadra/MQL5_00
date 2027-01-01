# 20 — Re-target a symbol to a different timeframe

**Use when:** you want the same instrument analysed on a faster or slower pair of timeframes (for example `D1`/`H1` → `H4`/`M15`), or you are moving a symbol onto a timeframe that was not registered yet.

**What it does:** the second growth axis from `README.md §7`. It changes the two timeframe fields in `profile.json`, refuses to touch any prompt, and — this is the part people forget — **retires the opportunities and visuals that were computed on the old timeframe**, because a level found on `H1` is not a level on `M15`.

**Expect:** `Config/timeframes.json` unchanged unless a token was genuinely missing, `profile.json` re-targeted, old opportunities closed as `superseded` with visuals archived, and a recommendation to run launcher 01.

---

```
TASK: retarget timeframes | SYMBOL: XAUUSD | READ_ONLY: false

Change the analysis timeframes of one symbol. Do not perform any market analysis, do not create
new opportunities, do not trade.

New values: CONTEXT_TF = H4   EXECUTION_TF = M15

Read:
- README.md §5 (placeholders), §7 (how to add a timeframe)
- Config/timeframes.json, Config/global.json (analysis block), Config/chart_style.json
- Symbols/XAUUSD/profile.json
- Prompts/00_system/visualization_policy.md, scheduling_policy.md, degradation_policy.md
- Symbols/XAUUSD/State/opportunities.json, triggers.json, chart_objects.json, current.json

Do, in this order:
1. Validate the pair: both tokens must exist in Config/timeframes.json → roles and minutes;
   execution must not be a longer duration than context. If a token is missing, add it to roles
   and minutes — nothing else in Config/ — and say so. If the pair is invalid, stop and report.
2. Check data availability for both new timeframes on this symbol: enough closed bars to satisfy
   Config/timeframes.json bars_required and analysis.min_bars_required. If not, report it before
   editing the profile — a re-target onto a timeframe with no history is a downgrade.
3. Edit Symbols/XAUUSD/profile.json → timeframes.context_timeframe and execution_timeframe.
   Also update chart.chart_timeframe only if it no longer equals the new execution timeframe.
   Change nothing else in the profile.
4. Retire the old-timeframe work, in state:
   - every opportunity in active[] and watch[] whose timeframe is not the new execution
     timeframe → status "superseded", with a reason note naming the retarget, moved to closed[]
     with the new timeframe recorded; realised_r stays null (it was never resolved)
   - every trigger whose timeframe is not one of the new timeframes → status "cancelled",
     reason "retarget"
   - every chart object belonging to a retired opportunity → deleted or archived per
     visualization_policy.md §5, registry status updated
   - current.json context block: set timeframe to the new context timeframe and mark it stale —
     data_status stays as it was, but as_of must not claim the old timeframe's read is current.
     Set direction and regime to "unknown" rather than carrying an old-timeframe conclusion.
5. Confirm: no prompt file was edited. Do not edit Prompts/, Schemas/ or Config/global.json.
6. No prompt version bump is required — and none may be invented to justify an edit you did not
   need to make.

Rules:
- Never keep an opportunity alive across a timeframe change. It was evidence on a different
  sample; carrying it over is the classic silent corruption.
- Never copy levels, zones or swings from the old timeframe into the new one.
- One symbol only.

Deliver:
1. The pair before/after, and whether Config/timeframes.json was edited.
2. What was retired, item by item: opportunity id, old timeframe, new status.
3. Objects removed or archived.
4. What the human must do next: run launcher 01 for this symbol, because the state is now
   deliberately stale on a new timeframe.

Write: Symbols/XAUUSD/profile.json, State/opportunities.json, State/triggers.json,
State/chart_objects.json, State/current.json, one journal record type "cycle_summary",
decision "retarget_timeframes", payload with the cycle_summary keys of
Prompts/00_system/history_policy.md §3 (modules_run: [], net_bias: "unknown",
state_files_written) plus {context_timeframe, execution_timeframe, retired_ids,
removed_objects}. Append to the journal; never rewrite it.
```

## Edit before sending

- Set the two new timeframe tokens. Everything else stays.
- After this, the symbol is effectively `uninitialized` for the new pair: run **01** next, and expect `NO_TRADE` more often until the new sample is established.
- To keep both views, re-target, run 01, and re-target back later — do not run two timeframe pairs against one `State/` folder at the same time.
