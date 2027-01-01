# Output Contract

`prompt_version: output_contract/1.0.0`

Every run must produce exactly the structures below. Anything else is a contract violation.

---

## 1. Run-level envelope

Every run returns a single envelope:

```
RUN_ID:     <YYYYMMDDTHHMMSSZ>-<short-uuid>
TASK:       full_cycle | trigger_check | context | news | execution | position_review
SYMBOL:     <code>
STATUS:     OK | PARTIAL | NOT_DUE | BLOCKED
DATA_STATUS: ok | partial | uninitialized | unavailable
FILES_WRITTEN: <comma-separated relative paths, or NONE>
REPORT:     <relative path to Reports/…md, or NONE>
```

`BLOCKED` requires a `BLOCK_REASON` line naming the missing input and the policy clause that blocked it.

## 2. Per-task output keys

### `context`
`direction`, `regime`, `zones.support[]`, `zones.resistance[]`, `swings.high`, `swings.low`, `volatility.level`, `volatility.range_quote`, `volatility.range_points`, `invalidation.bullish_break`, `invalidation.bearish_break`, `evidence_for[]`, `evidence_against[]`, `confidence`.

- `direction` ∈ `bullish | bearish | range | unknown`
- `regime` ∈ `trend | range | breakout | transition | unknown`
- `volatility.level` ∈ `low | normal | elevated | extreme | unknown`
- `zones[]` items: `{ "low": <price>, "high": <price>, "basis": "<short fact, e.g. 'closed-candle swing low 2026-11-25'>" }`
- No entry, SL or TP keys are permitted in a `context` payload.

### `news`
`window.days_back`, `window.days_forward`, `events[]`, `risk_windows[]`, `themes[]`, `calendar_status` (`ok | unavailable`).

- `events[]` items: `{ "title", "provider", "published_at"|"scheduled_at", "url", "classification": "confirmed|commentary|speculation", "importance": "low|medium|high", "bias": "bullish|bearish|neutral|unclear", "priced_in": "yes|no|unknown" }`
- `risk_windows[]` items: `{ "start_utc", "end_utc", "event_id", "importance" }`
- `calendar_status: "unavailable"` is allowed; inventing event times is not.

### `execution`
`bias`, `opportunities[]`, `no_trade_reasons[]`, `positions_snapshot`, `execution_decision`.

- `opportunities[]` items match `Schemas/opportunity.schema.json` and include `entry`, `stop_loss`, `take_profit`, `risk_reward`, `status`, `expires_at`, `chart_object`.
- If `opportunities` is empty, `no_trade_reasons[]` must be non-empty.
- `positions_snapshot`: `{ "source": "account"|"unavailable", "count": <int|null>, "items": [] }`
- `execution_decision` ∈ `none | analyse_only | order_prepared | order_sent`

## 3. Write targets

| Output | File |
|---|---|
| state snapshot per module | `Symbols/<SYM>/State/current.json` |
| opportunities | `Symbols/<SYM>/State/opportunities.json` |
| triggers | `Symbols/<SYM>/State/triggers.json` |
| chart registry | `Symbols/<SYM>/State/chart_objects.json` |
| journal record | `Symbols/<SYM>/Journal/<YYYY-MM>.jsonl` (append) |
| narrative | `Symbols/<SYM>/Reports/<YYYY-MM-DDTHHMMSSZ>_<task>.md` |
| raw evidence | `Shared/news_cache/<YYYY-MM-DD>_<SYM>.json`, `Shared/calendar_cache/<YYYY-MM>.json` |

A run that produces no new information writes nothing except its journal record.

## 4. Formatting rules

- All timestamps ISO-8601 UTC with `Z`. Local display time only in narrative, always suffixed with the offset.
- Prices are numbers, snapped to the symbol's `tick_size`; never strings, never with currency symbols.
- Counts are integers; ratios are numbers with at most 2 decimals.
- No prose in numeric or enum fields. No numbers hidden inside prose fields.
- Enumerations are closed: an unknown value must be reported as `unknown`, never as a new custom value.
- Empty collections are `[]`, missing scalar values are `null`; a field is omitted only where `scheduling_policy.md` says so for triggers.

## 5. Report rules

Narrative reports follow `Prompts/30_templates/`. Keep them concise: no restatement of unchanged background, no re-listing of headlines already recorded, no marketing language about profitability.

## 6. Prohibited outputs

- Claims of guaranteed profit, risk-free outcomes or historical inviolability.
- Any invented price, level, date, headline, event or account fact.
- A visual for a non-actionable scenario.
- An order, modification or close without an `authorization_ref` (`execution_policy.md`).
- Edits to `Prompts/`, `Config/` or `Schemas/`.
