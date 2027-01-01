# calendar_cache

Write-once monthly economic-calendar cache: `<YYYY-MM>.json`.

Stores scheduled events with `event_id`, `scheduled_at` (UTC), currency, importance and consensus/actual figures when available.

If the calendar source is unavailable on a run, write nothing here and record `calendar_status: "unavailable"` in `State/current.json`. Never synthesise event dates.
