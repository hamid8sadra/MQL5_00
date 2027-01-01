# ForexInsights

Prompt-and-state collection for an LLM market-analysis agent operating on MetaTrader 5 data.

This folder separates three things that must never be mixed:

1. **Instructions** — `Prompts/` (immutable, versioned, symbol/timeframe agnostic).
2. **Contracts and settings** — `Schemas/`, `Config/` (immutable during a run).
3. **Runtime state** — `Symbols/<SYMBOL>/State|Journal|Reports/`, `Shared/*_cache/` (mutable).

The collection is designed to grow along two axes — **symbols** and **timeframes** — without duplicating prompt logic.

---

## 1. Directory map

```
ForexInsights/
├── README.md                 this file
├── MANIFEST.json             machine-readable index of every file, role and version
├── CHANGELOG.md              version history of prompts, config and schemas
├── Prompts/                  INSTRUCTIONS (read-only at runtime)
│   ├── 00_system/            doctrine, policies, contracts
│   ├── 10_modules/           one file per analytical role (generic)
│   ├── 20_tasks/             orchestration entry points
│   └── 30_templates/         fixed report skeletons
├── Launchers/                copy-paste start messages (outside the contract)
├── Config/                   global tunables and registries
├── Schemas/                  JSON Schema contracts for every data file
├── Symbols/                  one folder per instrument (the only per-symbol code duplication)
│   └── XAUUSD/
│       ├── profile.json      symbol instance: digits, sessions, TFs, news drivers
│       ├── State/            small, rewritten snapshots
│       ├── Journal/          append-only monthly records (.jsonl)
│       └── Reports/          immutable human-readable run output
└── Shared/                   write-once evidence caches (cross-symbol)
    ├── news_cache/
    └── calendar_cache/
```

The previous flat collection (`Core/` + `XAUUSD/`) is not part of this tree. Nothing here reads it; it is recoverable from git commit `7954204` if a historical record is ever needed.

## 2. Load order (mandatory)

Any run must read files in this order:

1. `Config/global.json` → `Config/timeframes.json` → `Config/symbols.json` → `Config/chart_style.json`
2. `Symbols/<SYMBOL>/profile.json`
3. `Prompts/00_system/core.md` → `history_policy.md` → `scheduling_policy.md` → `visualization_policy.md` → `output_contract.md` → `degradation_policy.md` → `execution_policy.md`
4. `Prompts/10_modules/*` (only the modules required by the task)
5. `Prompts/20_tasks/full_cycle.md` or `trigger_check.md`
6. `Symbols/<SYMBOL>/State/*.json` (current, opportunities, triggers, chart_objects)
7. `Symbols/<SYMBOL>/Journal/` (latest partition, tail only)
8. `Shared/*_cache/` (only the dates/windows required)

Schemas in `Schemas/` are read when writing data, not before analysis.

## 3. Reference rules

- All internal references use paths **relative to `ForexInsights/`**, written as `Symbols/XAUUSD/State/current.json`.
- A prompt may reference another **prompt**, a **config**, a **schema** or a **state file**.
- A prompt is **never** a data source, and a state file is **never** an instruction. `Prompts/10_modules/execution_timeframe.md` therefore reads `State/current.json`, not `context_timeframe.md`.
- Every record in the journal must name the prompt path and version that produced it.

## 4. Write-scope matrix

| Path | Writer | Mode |
|---|---|---|
| `Prompts/**`, `Config/**`, `Schemas/**`, `README.md`, `MANIFEST.json`, `CHANGELOG.md` | human only | immutable, bump version + `CHANGELOG.md` |
| `Shared/news_cache/<YYYY-MM-DD>_<SYMBOL>.json`, `Shared/calendar_cache/<YYYY-MM>.json` | fetch step | write-once per date |
| `Symbols/<SYM>/State/current.json` | analysis run | atomic rewrite, schema-validated |
| `Symbols/<SYM>/State/opportunities.json` | analysis run | atomic rewrite, schema-validated |
| `Symbols/<SYM>/State/triggers.json` | analysis run | atomic rewrite, schema-validated |
| `Symbols/<SYM>/State/chart_objects.json` | analysis run | atomic rewrite, follows chart reality |
| `Symbols/<SYM>/Journal/<YYYY-MM>.jsonl` | analysis run | **append-only** |
| `Symbols/<SYM>/Reports/<timestamp>_<task>.md` | analysis run | write-once |

Atomic rewrite = write to `<file>.tmp` in the same folder, validate against schema, then replace.

## 5. Placeholders used by generic prompts

| Token | Source |
|---|---|
| `{SYMBOL}` | `Symbols/<SYMBOL>/profile.json → symbol` |
| `{CONTEXT_TF}` | `profile.json → context_timeframe` |
| `{EXECUTION_TF}` | `profile.json → execution_timeframe` |
| `{LIFETIME_CANDLES}` | `profile.json → lifetime_candles`, default `Config/global.json → analysis.candle_lifetime` |
| `{MIN_RR}` | `profile.json → min_rr`, default `Config/global.json → analysis.min_risk_reward` |
| `{RUN_ID}` | generated once per run: `<YYYYMMDDTHHMMSSZ>-<short-uuid>` |
| `{NOW_UTC}` | run start, ISO-8601 `Z` |

## 6. How to add a symbol

1. Add the code to `Config/symbols.json → symbols[]` with `enabled: true`.
2. `copy Symbols\XAUUSD Symbols\EURUSD` (or create the folder), then edit `profile.json`: symbol, aliases, digits, tick size, contract size, sessions, `context_timeframe`, `execution_timeframe`, `news.drivers`, `news.keywords`.
3. Reset `State/*.json` to the uninitialized skeletons (`data_status: "uninitialized"`).
4. Leave `Journal/` and `Reports/` empty.
5. **No prompt file changes.**

## 7. How to add a timeframe

1. Add the token to `Config/timeframes.json → roles.context` or `roles.execution`, and its minutes to `minutes`.
2. Set `profile.json → context_timeframe` or `execution_timeframe`.
3. **No prompt file changes.** Rectangle lifetime and RR stay driven by `{LIFETIME_CANDLES}` / `{MIN_RR}`.

## 8. Conventions

- Folders: lowercase, plural for collections. Numbered prefixes only inside `Prompts/` (load order).
- Documents `kebab-case.md`; data `snake_case.json` / `.jsonl`; no project prefix in filenames (the root folder is the namespace).
- Timestamps are ISO-8601 UTC with `Z`. Filename-safe form replaces `:` with nothing: `2027-01-04T090000Z`.
- Identifiers are `<RUN_ID>-<TYPE>-<NN>`; never derive identity from a timestamp alone.
- No prose in numeric fields, no numbers in prose-only fields; enums are closed sets defined in `Schemas/`.

## 9. Non-negotiables

- Never invent prices, levels, events or data. Unavailable data is recorded as unavailable (`degradation_policy.md`).
- Confirmed signals use closed candles only.
- `NO_TRADE` is a valid and expected output.
- Analysis permission never implies execution permission (`execution_policy.md`).
- No file in `Prompts/`, `Config/` or `Schemas/` is edited by an automated run.
