# Reports — write-once narrative output

One file per completed run:

`<YYYY-MM-DDTHHMMSSZ>_<task>.md` — e.g. `2027-01-04T090000Z_full_cycle.md`

- `task` ∈ `full_cycle | context | news | execution | position_review`
- Timestamps are the run's `created_at` in UTC, colons removed for filename safety.
- Content follows `Prompts/30_templates/report_trading.md` (or the matching template).
- Reports are immutable: a correction is a new report that references the old one by `RUN_ID`.
- Retention: `Config/global.json → retention.reports_days_online`.

Reports are for humans. They are **not** a data source for later runs — later runs read `State/` and `Journal/`.
