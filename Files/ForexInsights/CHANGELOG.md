# Changelog — ForexInsights

Format: `MAJOR.MINOR.PATCH` per artifact group. `MAJOR` = breaking change to a record or state shape.
Every prompt and schema file carries its own version in its header; bump it here when it changes.

## 1.0.0 — 2027-01-01

Initial restructure. Replaces the flat `Core/` + `XAUUSD/` collection, which is not carried into this tree (recoverable from git commit `7954204`).

### Added
- `Prompts/00_system/`: `core.md`, `history_policy.md`, `scheduling_policy.md`, `visualization_policy.md`, `output_contract.md`, `degradation_policy.md`, `execution_policy.md`.
- `Prompts/10_modules/`: `context_timeframe.md`, `execution_timeframe.md`, `news_intelligence.md`, `position_review.md`.
- `Prompts/20_tasks/`: `full_cycle.md`, `trigger_check.md`.
- `Prompts/30_templates/`: `report_context.md`, `report_news.md`, `report_trading.md`.
- `Config/`: `global.json`, `timeframes.json`, `symbols.json`, `chart_style.json`.
- `Schemas/`: `state`, `opportunity`, `trigger`, `record`, `manifest`.
- `Symbols/XAUUSD/`: `profile.json`, uninitialized `State/*.json`, empty `Journal/`, `Reports/`.
- `Shared/`: `news_cache/`, `calendar_cache/` (write-once evidence).

### Changed (vs the previous flat collection)
- Prompts are generic in `{SYMBOL}` / `{CONTEXT_TF}` / `{EXECUTION_TF}` / `{LIFETIME_CANDLES}` / `{MIN_RR}`; the symbol/timeframe binding moved to `Symbols/<SYM>/profile.json`.
- `forex_insight_XAUUSD_history.json` split into `State/current.json`, `State/opportunities.json`, `State/triggers.json`, `State/chart_objects.json` and the append-only `Journal/<YYYY-MM>.jsonl`.
- Review scheduling has exactly one owner (`scheduling_policy.md` + `State/triggers.json`); prompts no longer contain schedule prose.
- Rectangle/opportunity visualisation parameterised (was hard-coded to H1 and 25 candles in `core.md`).
- Execution policy now exists as a file (was a dangling reference) and defaults to `analysis_only`.
- All state files carry `schema_version`; all records carry `run_id`, `prompt_path`, `prompt_version`.

### Removed
- Per-symbol duplicated prompt files (one copy per symbol would have been required for every new instrument).
- `NEWS` treated as a timeframe sibling.
- Prose values inside typed JSON fields (`positions: "Not available ..."`).
- `forex_insight_` filename prefix and mixed-case folder/file naming.
- The `old/` snapshot of the previous collection: it is not kept in the tree, only in git history (`7954204`).

### Not migrated
- The market content of the previous collection was intentionally left behind. The new state files start at `data_status: "uninitialized"`; no historical analysis was carried over and no numbers were copied.
