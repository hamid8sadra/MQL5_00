# 13 — Data readiness check

**Use when:** a run came back `BLOCKED` or `PARTIAL` and you need to know which input is actually missing, before you start doubting the analysis.

**What it does:** a read-only probe of every input the cycle needs, reported as a table. Writes nothing.

**Expect:** a PASS/FAIL grid. Every FAIL names the file or tool and the minimum required.

---

```
TASK: data readiness | SYMBOL: XAUUSD | READ_ONLY: true

Do not analyse, do not write any file, do not change any state.
Only report whether each required input is available and fresh enough.

Read-only checks:

Files
1. Config/global.json, timeframes.json, symbols.json, chart_style.json  — exist and parse.
2. Symbols/XAUUSD/profile.json  — exists and parses.
3. Symbols/XAUUSD/State/current.json, opportunities.json, triggers.json, chart_objects.json
   — exist; validate against Schemas/*.schema.json; report data_status of current.json.
4. Prompts/00_system/*.md and Prompts/10_modules/*.md — all present; report each prompt_version.
5. Schemas/*.schema.json — all present.

Market data  (this is what usually blocks a run)
6. Closed {CONTEXT_TF} bars available: count them against Config/timeframes.json bars_required.context
   and analysis.min_bars_required. Report the count, the oldest and the newest closed bar time.
7. Closed {EXECUTION_TF} bars available: same test.
8. Symbol properties readable: digits, point, tick_size, contract_size, volume min/max/step,
   stops level, freeze level, spread. Say which are readable and which are not.
9. Session state: is the market open now, and is this a thin/holiday period?

Optional inputs
10. Account positions readable? (yes/no — never print balances, tickets or account numbers)
11. Economic calendar reachable? (yes/no, plus last successful fetch date if cached)
12. News feed reachable? (yes/no, plus newest item time in Shared/news_cache)
13. Chart object tool available? (yes/no)

Output: one table — Input | Required by | Status PASS/FAIL | Detail (counts, timestamps, minimums).
Then: BLOCKING list (inputs whose absence forces BLOCKED, per degradation_policy.md)
      and DEGRADING list (inputs whose absence only lowers confidence).

Do not attempt to fix anything.
```

## Edit before sending

- Symbol and the two timeframes.
- Read the `BLOCKING` list first. In practice it is almost always item 6, 7 or 8 — bars or symbol properties.
