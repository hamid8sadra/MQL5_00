# Degradation Policy

`prompt_version: degradation_policy/1.0.0`

Defines what a run does when an input, tool or dataset is missing. The default is always: **record the gap, never fabricate**.

---

## 1. `data_status` levels

| Level | Meaning | Effect |
|---|---|---|
| `ok` | all required inputs present and fresh | full analysis allowed |
| `partial` | some inputs missing but the decision is still defensible | analysis allowed; confidence capped at `medium`; gap listed in `evidence_against` |
| `uninitialized` | no prior state for this symbol | first-run mode: analysis allowed, no "change vs previous" claims |
| `unavailable` | a required input for this task is missing | the task is `BLOCKED`; no values produced for that module |

`Config/global.json → degradation` holds the hard switches (`block_on_missing_positions`, `block_on_missing_calendar`, `block_on_missing_history`).

## 2. Input-specific handling

| Missing input | Handling |
|---|---|
| Account / positions | `positions_snapshot.source = "unavailable"`, `items: []`, `count: null`. Analysis may continue; **execution is blocked** (`execution_decision: "analyse_only"` at most). Never assume flat. |
| Economic calendar | `news.calendar_status = "unavailable"`. News module still reports published headlines; it must state that event times are unverified and must **not** invent dates. A `datetime` trigger before the next session open is mandatory in this case. |
| News feed | News module `BLOCKED`; execution module runs with a news risk note and reduced confidence. No `news_event` triggers can be proposed. |
| Bar history shorter than `min_bars_required` | That timeframe is `unavailable`; the module `BLOCKED`. Do not compute structure on an inadequate sample. |
| Context snapshot missing for the execution module | Execution module runs standalone at `data_status: "partial"`, caps confidence at `low`, and must not claim higher-timeframe agreement. |
| Prior journal / state absent | `uninitialized`; skip change comparisons; record `supersedes: null`. |
| Chart unavailable / wrong timeframe | Skip drawing, record `chart_tf_mismatch`, keep the opportunity itself valid. |

## 3. Market-condition degradation

- Holiday, weekend, rollover or off-session prints: `quality: "thin"`. A thin print may not create, confirm or invalidate a signal.
- Wide spread relative to the symbol's normal spread: reduce confidence, prefer no entry.
- Gap risk around an event: any opportunity whose SL sits inside the gap window is `invalidated` rather than carried.
- Insufficient liquidity is a reason for `NO_TRADE`, not a reason for a wider stop.

## 4. Never do these

- Fill a missing value with the last known value and present it as current.
- Estimate an event time, a release value or an interest-rate expectation.
- Convert an unavailable data source into a plausible narrative.
- Present a `partial` analysis as `ok`.
- Retry silently more than once per source per run; report the failure instead.

## 5. Recording

Every degraded run writes:

- `data_status` at record level,
- the specific missing input in `evidence_against[]`,
- a `_note` in `payload` naming the policy clause applied,

and the report leads with a **Data gaps** section before the analysis.
