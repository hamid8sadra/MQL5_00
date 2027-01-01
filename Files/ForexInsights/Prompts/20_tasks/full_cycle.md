# Task — Full Cycle

`prompt_version: full_cycle/1.0.0`

Full analysis cycle for one symbol. Entry point for scheduled and on-demand runs.

---

## 0. Preconditions

- Symbol resolved through `Config/symbols.json → alias_map`. Unknown symbol → stop with `BLOCKED`.
- `Symbols/{SYMBOL}/profile.json` exists and is readable. Missing → `BLOCKED`, do not improvise a profile.

## 1. Initialise

1. `{NOW_UTC}` = current UTC time. `{RUN_ID}` = `<YYYYMMDDTHHMMSSZ>-<short-uuid>`. Generated once, reused by every record of this cycle.
2. Load, in order: `Config/global.json`, `timeframes.json`, `symbols.json`, `chart_style.json`, then `Symbols/{SYMBOL}/profile.json`.
3. Resolve `{CONTEXT_TF}`, `{EXECUTION_TF}`, `{LIFETIME_CANDLES}`, `{MIN_RR}` from the profile (falling back to `Config/global.json`).
4. Load the system prompts: `core.md`, `history_policy.md`, `scheduling_policy.md`, `visualization_policy.md`, `output_contract.md`, `degradation_policy.md`, `execution_policy.md`.
5. Read `State/current.json`, `opportunities.json`, `triggers.json`, `chart_objects.json`. Absent files → create from the schema skeletons with `data_status: "uninitialized"`.

## 2. Trigger decision

Run `Prompts/20_tasks/trigger_check.md` logic first. If no trigger fired and the cycle was not manually requested, stop with `NOT_DUE` and write nothing.

## 3. Module sequence (fixed order)

| # | Module | Purpose | Writes |
|---|---|---|---|
| 1 | `position_review.md` | audit existing positions/opportunities | `current.position_review`, opportunities, registry |
| 2 | `context_timeframe.md` | `{CONTEXT_TF}` environment | `current.context` |
| 3 | `news_intelligence.md` | events and risk windows | `current.news`, `Shared/*_cache` |
| 4 | `execution_timeframe.md` | opportunities, visuals, decision | `current.execution`, opportunities, triggers, registry |
| 5 | this file | consolidation | journal `cycle_summary`, report |

Rules:
- Order is not optional: the execution module must see the refreshed context and news.
- A `BLOCKED` context module downgrades the execution module to `partial` (see `degradation_policy.md`); it does not cancel the cycle unless bar history itself is unavailable.
- If the news module is `BLOCKED`, continue and cap confidence.

## 4. Consolidation

1. Merge accepted `next_review_request` proposals into `State/triggers.json` (`scheduling_policy.md` §5): dedupe, expire, cap at 12 pending, enforce the minimum set.
2. Validate every written JSON against `Schemas/`. On validation failure: revert the file, write `data_status: "partial"`, and report the failed file.
3. Append one journal record per module plus one `cycle_summary` with `run_id`.
4. Write one report from `Prompts/30_templates/report_trading.md` at `Reports/<YYYY-MM-DDTHHMMSSZ>_full_cycle.md`.

## 5. Completion checklist

- [ ] `run_id` identical across all records of this cycle
- [ ] every record carries `prompt_path` and `prompt_version`
- [ ] opportunities deduplicated against existing ones
- [ ] at most one visual per active opportunity; registry matches the chart
- [ ] no orphaned object, no foreign object touched
- [ ] at least one `datetime` trigger pending
- [ ] `NO_TRADE` recorded with at least two reasons if applicable
- [ ] no invented price, level, event or account fact
- [ ] no order sent unless `execution.mode` permits and `authorization_ref` is present

## 6. Return

The run envelope from `output_contract.md` §1 plus the compact report.
