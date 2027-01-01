# 12 — Weekly review of closed opportunities

**Use when:** once a week, to see whether the framework's reads were right, wrong, or just lucky — without letting hindsight rewrite the record.

**What it does:** reads `closed[]` and the journal, produces outcome statistics and a list of recurring defects. Writes one `cycle_summary` record and one report. **Does not** change any past decision and does not create new opportunities.

**Expect:** counts by status, average risk/reward realised, and a list of process defects to fix in `Prompts/` or `Config/` (which you then edit yourself, deliberately).

---

```
TASK: weekly review | SYMBOL: XAUUSD | READ_ONLY: true

Review the last 30 days of closed opportunities and decisions. Do not re-analyse the market.
Do not create, modify or reopen any opportunity. Do not edit any file except the one report
and one cycle_summary journal record.

Read:
- Symbols/XAUUSD/State/opportunities.json  (closed[], watch[])
- Symbols/XAUUSD/Journal/{YYYY-MM}.jsonl  (all records in the window)
- Symbols/XAUUSD/Reports/  (the reports in the window)
- Prompts/00_system/history_policy.md, output_contract.md

Produce:
1. Counts by closed status: hit_tp, hit_sl, expired, invalidated, superseded, missed_entry.
2. For hit_tp / hit_sl: planned RR vs realised R, average and distribution. Say clearly that a
   small sample proves nothing about future performance.
3. Expiry reasons: how many were invalidated by an event, by a structure break, by time, by disuse.
4. NO_TRADE share: how many runs decided NO_TRADE, and whether that was justified by what happened next.
5. Confidence calibration: hit rate at low / medium / high confidence. Flag if "high" is not the best bucket.
6. Process defects found in the records, each with the file that would need fixing:
   - missing fields, wrong enum values, prose in numeric fields
   - opportunities closed with no stated reason
   - triggers that could never fire (wrong type, wrong level, expired on creation)
   - duplicated or near-duplicate opportunities
   - inconsistent timestamps or non-UTC values
7. Up to five concrete, minimal changes to Config/ or Prompts/ that would have prevented the
   top defects — described, not applied.

Rules:
- Do not grade the analysis with hindsight. Grade the process.
- Never claim the framework is profitable or improving based on this sample.
- Quote the record_id for every claim.

Write: one cycle_summary record with decision "weekly_review", one report under Reports/.
```

## Edit before sending

- Symbol and window (`30 days`).
- This is the launcher that tells you whether to trust the thing at all. Run it honestly and expect unflattering output.
