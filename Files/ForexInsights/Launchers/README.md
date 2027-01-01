# Launchers — copy-paste start messages

`launcher_version: 1.1.0`

These files are **not** part of the analysis procedure. They are the message you paste into the chat to start a run. Nothing in `Prompts/`, `Config/` or `Schemas/` refers to this folder, and it is safe to add, rename or delete files here.

## Rules

1. Open a file, copy the fenced block, replace the placeholders, send it.
2. One symbol per run. Never two symbols in one message. The only exceptions are `11` (it *creates* a symbol) and `20` (it re-targets one) — neither analyses the market.
3. Do not paste two launchers at once.
4. These launchers never raise the execution mode. `Config/global.json → execution.mode` stays `analysis_only`; nothing here sends an order.
5. Launchers `14`–`20` are maintenance, not analysis: they repair the store (triggers, visuals, profile, integrity, timeframes) or record what you did by hand. None of them produces a market view, and each one states exactly what it may write.

## Placeholders

| Token | Replace with | Default |
|---|---|---|
| `{SYMBOL}` | registry code from `Config/symbols.json` | `XAUUSD` |
| `{CONTEXT_TF}` | higher timeframe from `Symbols/{SYMBOL}/profile.json` | `D1` |
| `{EXECUTION_TF}` | entry timeframe | `H1` |
| `{YYYY-MM}` | current UTC month, for the journal path | e.g. `2027-01` |
| `{RUN_ID}` | only when referencing a previous run | from the run envelope |

## Index

| # | File | Use it when |
|---|---|---|
| 01 | `01-first-run.md` | first ever run for a symbol, or after editing any prompt |
| 02 | `02-daily-quick.md` | routine run: "insights + is there an opportunity?" |
| 03 | `03-trigger-check.md` | cheap check, no analysis, no writes |
| 04 | `04-insight-only.md` | you want the read but no opportunity registered |
| 05 | `05-opportunity-audit.md` | re-test what is already open or pending |
| 06 | `06-news-only.md` | event/risk check before a session |
| 07 | `07-context-only.md` | higher-timeframe structure refresh |
| 08 | `08-explain-last-decision.md` | understand why the last run decided what it decided |
| 09 | `09-verify-run.md` | post-run audit: did it follow the contract? |
| 10 | `10-fix-wrong-record.md` | a record contains a wrong or invented value |
| 11 | `11-add-new-symbol.md` | onboard a new instrument |
| 12 | `12-weekly-review.md` | weekly look at closed opportunities |
| 13 | `13-data-readiness.md` | before blaming the analysis, check the inputs |
| 14 | `14-trigger-maintenance.md` | `triggers.json` is noisy: dedupe, expire, cap, minimum set |
| 15 | `15-visual-audit.md` | chart objects and the registry disagree, or the chart looks wrong |
| 16 | `16-broker-profile-check.md` | verify `profile.json` contract values against the terminal |
| 17 | `17-pretrade-validation.md` | check an active opportunity against every execution precondition — sends nothing |
| 18 | `18-log-manual-fill.md` | you traded by hand and the state does not know it yet |
| 19 | `19-month-rollover.md` | new UTC month, or a full schema/integrity sweep before you trust the store |
| 20 | `20-change-timeframe.md` | re-target a symbol to a different context/execution pair |

## By situation

| Situation | Launcher |
|---|---|
| Very first run, or after editing a prompt | 01 |
| Routine check | 02 |
| Cheap "is a review due?" | 03 |
| Read only, no opportunity | 04 |
| Quote me on what is already open | 05 |
| Event risk before a session | 06 |
| Higher timeframe moved | 07 |
| Why did it say that? | 08 |
| Did it obey its own contract? | 09 |
| A number in the journal is wrong | 10 |
| New instrument | 11 |
| Week is over | 12 |
| `BLOCKED` / `PARTIAL` — which input? | 13 |
| Opportunity is active, I am about to place it | 17 |
| I placed it myself | 18 |
| Chart is a mess | 15 |
| Will this fire at all before Monday? | 14 |
| Lot size looks wrong / new broker | 16 |
| First session of a new month | 19 |
| Same instrument, different clock | 20 |

## TASK tokens

`Prompts/00_system/output_contract.md §1` closes the `TASK` field to six values:
`full_cycle`, `trigger_check`, `context`, `news`, `execution`, `position_review`.
Launchers that map onto one of those tasks use the contract token verbatim (`01`, `02`, `03`,
`06`, `07`, `17`, `18`). The rest are audits, corrections or onboarding — they have no contract
equivalent and carry a descriptive label (`insight only`, `explain`, `verify`, `correction`,
`weekly review`, `data readiness`, `chart audit`, `integrity check`, …). Never invent a sixth kind
of *analysis* task in a launcher; if a new one is ever needed, it belongs in `output_contract.md`
first.

## Maintenance launchers (14, 15, 16, 19, 20)

These five do **not** follow the analysis contract: they write no `context`/`news`/`execution`
records and produce no market view. Each writes at most one `cycle_summary` record with its own
`decision` value (`trigger_maintenance`, `chart_maintenance`, `profile_verification`,
`integrity_check`, `retarget_timeframes`) so the journal stays a complete history of every change
to the store. Launcher 17 also writes a `cycle_summary` (`pretrade_validation`) and launcher 18
writes a `position_review` like any other review.

## Expected envelope (every run)

```
RUN_ID / TASK / SYMBOL / STATUS / DATA_STATUS / FILES_WRITTEN / REPORT / DECISION / EXECUTION
```

`STATUS: NOT_DUE` and `DECISION: NO_TRADE` are normal results, not failures.
