# 01 — First run (full, explicit)

**Use when:** first run for a symbol, the state is still `uninitialized`, or you have edited any file in `Prompts/`, `Config/` or `Schemas/` since the last run.

**What it does:** full cycle with the complete load order spelled out, so nothing is skipped and no prompt is mistaken for data.

**Expect:** `STATUS: OK` or `PARTIAL`; `DATA_STATUS` moving from `uninitialized` to `ok`/`partial`; new report; journal record appended.

---

```
TASK: full_cycle
SYMBOL: XAUUSD
WORKSPACE: MQL5\Files\ForexInsights   (all paths below are relative to this root)
REASON FOR THIS RUN: manual request  (trigger type = manual)

Execute Prompts/20_tasks/full_cycle.md.

Load in this exact order and treat the files as instructions, not as data:
1. Config/global.json, Config/timeframes.json, Config/symbols.json, Config/chart_style.json
2. Symbols/XAUUSD/profile.json
3. Prompts/00_system/core.md
4. Prompts/00_system/history_policy.md
5. Prompts/00_system/scheduling_policy.md
6. Prompts/00_system/visualization_policy.md
7. Prompts/00_system/output_contract.md
8. Prompts/00_system/degradation_policy.md
9. Prompts/00_system/execution_policy.md
10. Prompts/20_tasks/full_cycle.md
11. Prompts/10_modules/position_review.md
12. Prompts/10_modules/context_timeframe.md
13. Prompts/10_modules/news_intelligence.md
14. Prompts/10_modules/execution_timeframe.md
15. Prompts/30_templates/report_trading.md
16. Symbols/XAUUSD/State/current.json, opportunities.json, triggers.json, chart_objects.json
17. Symbols/XAUUSD/Journal/{YYYY-MM}.jsonl  — read the tail only (last 5 records)

Placeholders:
{SYMBOL}=XAUUSD   {CONTEXT_TF}=D1   {EXECUTION_TF}=H1
{LIFETIME_CANDLES}=25   {MIN_RR}=2.0

Data rules:
- Use MetaTrader market data for closed D1 and H1 bars and for symbol properties.
- Closed candles only. No forming-candle signals.
- Never invent a price, level, headline, event time or account value.
- If data is missing, follow Prompts/00_system/degradation_policy.md and say so.

Deliver:
1. The run envelope required by Prompts/00_system/output_contract.md.
2. The report written to Symbols/XAUUSD/Reports/.
3. A closing answer to one question: is there an actionable opportunity right now? YES or NO.
   - If YES: side, entry, stop-loss, take-profit, risk/reward, expiry, and what invalidates it.
   - If NO: the two strongest reasons, and what price or condition would change the answer.
```

## Edit before sending

- `SYMBOL`, `{CONTEXT_TF}`, `{EXECUTION_TF}`, and every `{YYYY-MM}` (current UTC month).
- If the journal partition for the current month does not exist yet — normal on the first run of a month — delete list item 17 rather than inventing the path.
