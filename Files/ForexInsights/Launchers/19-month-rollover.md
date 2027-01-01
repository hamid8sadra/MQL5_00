# 19 — Month rollover: integrity, retention, new partition

**Use when:** the first run of a new UTC month (`{YYYY-MM}` changed and the journal path the other launchers name no longer exists), or any time you want the whole store checked against its schemas before trusting it.

**What it does:** verifies the closing month's journal is intact and append-only, confirms the seq/id numbering is coherent across the boundary, re-validates every state file against `Schemas/`, and lists — but does **not** delete — what `Config/global.json → retention` makes eligible for cleanup.

**Expect:** a per-month record count, an integrity verdict, and a deletion list you execute yourself, deliberately.

---

```
TASK: integrity check | SYMBOL: XAUUSD | READ_ONLY: false | DESTRUCTIVE: none

Housekeeping at a month boundary. Do not analyse the market, do not create or modify
opportunities, do not draw, do not trade.

Read:
- README.md (§4 write-scope matrix, §8 conventions)
- Prompts/00_system/history_policy.md, output_contract.md, scheduling_policy.md
- Config/global.json (retention, time blocks)
- Schemas/state.schema.json, opportunity.schema.json, trigger.schema.json,
  record.schema.json, chart_objects.schema.json
- Symbols/XAUUSD/Journal/ (every .jsonl partition present)
- Symbols/XAUUSD/State/*.json
- Symbols/XAUUSD/Reports/, Shared/news_cache/, Shared/calendar_cache/

Do:
1. Journal integrity, per partition:
   - every line parses as JSON and validates against record.schema.json
   - record_id unique within the partition and unique across partitions
   - seq monotonic within the run_id groups; no duplicate seq with the same run_id
   - created_at monotonically non-decreasing within each run_id group
   - the file is append-only: no truncated final line, no rewritten history visible. A partially
     written last line is reported by line number, never patched
   - every prompt_path exists and its prompt_version matches the file header
   Report any bad line by line number. Do NOT repair, do NOT rewrite, do NOT delete.
2. State integrity: each State/*.json parses and validates; report data_status, updated_at,
   counts (active/watch/closed, pending triggers, registered objects) and whether the
   last_record_id of each block exists in the journal.
3. Month boundary: for the new month {YYYY-MM}, confirm whether the partition exists. If it does
   not, that is normal — the next run creates it on first append. Check that the counters
   (next_opportunity_seq, next_trigger_seq) are consistent with the ids already issued, so the
   new month cannot re-issue an id.
4. Retention report, applying Config/global.json → retention (journal_months_online,
   compress_after_months, reports_days_online, state_snapshots_kept, news_cache_days_online):
   list every file that is eligible, with its age and size. Print this as a table and stop.
   Do not delete, do not compress, do not move. Deletion is a human action.
5. Note any orphan: a report with no matching journal record, a chart object registered for an
   opportunity id that does not exist, a news_cache date with no news record.

Rules:
- Nothing outside Symbols/XAUUSD/State/ may be written by this run.
- Never delete, never truncate, never rename a journal partition, never "fix" a record here —
  a wrong record is launcher 10's job, and it corrects by appending.
- Never invent a missing record to make a count match.
- One symbol only; other symbols are reported as "not checked".

Deliver:
1. Journal table: partition | lines | first record_id | last record_id | valid/invalid.
2. Integrity verdict per area: JOURNAL_OK / JOURNAL_BROKEN, STATE_OK / STATE_BROKEN, and the
   exact line or field for every failure.
3. Counter consistency: next_opportunity_seq, next_trigger_seq, and whether they are safe.
4. The retention table (eligible files, ages) with the one-line note that nothing was deleted.
5. The orphan list, or "none".

Write: one journal record: type "cycle_summary", decision "integrity_check", payload with the
cycle_summary keys of Prompts/00_system/history_policy.md §3 (modules_run: [],
net_bias: "unknown", state_files_written: []) plus
{partitions, lines_total, invalid_lines, state_status, retention_candidates}.
No report file required. No state rewrite unless a counter is provably inconsistent — and if it
is, report it first and fix only the counter.
```

## Edit before sending

- Symbol and the new `{YYYY-MM}`.
- Run it on the first session of the month, before launcher 02 — otherwise the first record of the new partition is written into a store nobody has checked.
- The retention table is deliberately a to-do list, not an action. Deleting journal history to save disk is how an audit trail becomes a rumour.
