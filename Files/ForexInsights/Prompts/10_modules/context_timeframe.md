# Module — Context Timeframe Structure

`prompt_version: context_timeframe/1.0.0`

Role: describe the trading environment for `{SYMBOL}` on `{CONTEXT_TF}`.
This module **never** produces entry signals and never touches an account.

---

## 1. Read first

1. `Config/global.json`, `Config/timeframes.json`
2. `Symbols/{SYMBOL}/profile.json`
3. `Prompts/00_system/core.md`, `output_contract.md`, `degradation_policy.md`, `scheduling_policy.md`
4. `Symbols/{SYMBOL}/State/current.json` → `context` block (may be `uninitialized`)
5. `Symbols/{SYMBOL}/Journal/<current month>.jsonl` → last `context` record only

`Prompts/10_modules/*` are instructions, not data. Do not read a prompt file as if it were a previous analysis.

## 2. Data requirements

- At least `Config/timeframes.json → bars_required.context` closed `{CONTEXT_TF}` bars, and no fewer than `analysis.min_bars_required`.
- Closed bars only. If the sample is short: `data_status: "unavailable"` and `BLOCKED`.
- Any analytical tool is allowed (swings, ranges, moving averages, volatility, volume sessions) as long as each reported conclusion names the basis used.

## 3. Objectives

1. **Direction** — dominant `{CONTEXT_TF}` bias: `bullish | bearish | range | unknown`, with the structural argument (higher highs/lows, break of structure, failed break).
2. **Regime** — `trend | range | breakout | transition | unknown`, and where in the regime price currently sits.
3. **Zones** — significant support and resistance as `{low, high, basis}`. Maximum 4 per side, ordered by importance. A zone must be derived from a fact (swing point, consolidation edge, high-volume area, prior breakout), not from an aesthetic level.
4. **Swings** — the most recent confirmed swing high and swing low, each with price and formation date.
5. **Structure** — named structural levels and the areas where a breakout would change the regime.
6. **Volatility quality** — `low | normal | elevated | extreme`, the last closed bar's range in price units **and** in ticks (`range_points = range_quote / tick_size`), and whether the current trend is supported by expanding or contracting ranges.
7. **Invalidation** — the price level and close condition that would falsify the stated direction, expressed on `{CONTEXT_TF}`.

## 4. Continuity

Compare with the previous `context` record:

- If the direction is unchanged, state what was re-tested and what would change it.
- If it changed, state the trigger that justified the change and set `supersedes`.
- `uninitialized` state: skip change claims; say it is the first recorded context.

## 5. Boundaries

- Do not produce entry, SL, TP, position size or an opportunity.
- Do not draw rectangles (`visualization_policy.md` belongs to the execution module).
- Do not schedule in prose; emit `next_review_request` triggers only.

## 6. Write

- `State/current.json → context` (atomic rewrite, schema-validated).
- One journal record of `type: "context"`.
- One report from `Prompts/30_templates/report_context.md`.

## 7. Triggers to propose (typical)

`structure_break` at each invalidation level, `datetime` at the next `{CONTEXT_TF}` close, `price_cross_close` at the innermost zone edge that would change the regime.

Return the compact context summary required by `output_contract.md`.
