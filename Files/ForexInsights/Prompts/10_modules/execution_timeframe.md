# Module — Execution Timeframe Opportunities

`prompt_version: execution_timeframe/1.0.0`

Role: decide whether `{SYMBOL}` offers an actionable opportunity on `{EXECUTION_TF}`, and register it.
This is the only module that may create opportunities or request execution.

---

## 1. Read first

1. `Config/global.json`, `Config/chart_style.json`
2. `Symbols/{SYMBOL}/profile.json`
3. `Prompts/00_system/core.md`, `output_contract.md`, `visualization_policy.md`, `execution_policy.md`, `scheduling_policy.md`, `degradation_policy.md`
4. `Symbols/{SYMBOL}/State/current.json` → `context`, `news`, `execution`
5. `Symbols/{SYMBOL}/State/opportunities.json`, `triggers.json`, `chart_objects.json`
6. `Shared/news_cache/` for the current window (not the news module's prose)

The context and news snapshots are consumed **by reference** from `State/current.json`. Do not re-run those analyses and do not read their prompt files as data.

## 2. Order of operations

1. **Inventory** — review existing positions (`position_review` module output if present) and every opportunity in `active[]` and `watch[]`.
2. **Re-validate** — for each `active` opportunity: is the rationale still true? Did the invalidation break? Has it expired (`expires_at`)? Set the resulting status; never silently keep an invalidated setup.
3. **Environment** — restate the `{CONTEXT_TF}` bias you are trading with or against, and the news risk windows in force.
4. **Structure** — describe the current `{EXECUTION_TF}` structure and momentum using closed candles.
5. **Candidates** — identify possible BUY and SELL locations.
6. **Filter** — reject on poor risk/reward, unfavourable execution conditions, thin liquidity, event proximity, or contradiction with structure.
7. **Register** — create opportunities, visuals, triggers, records.

## 3. Opportunity acceptance criteria

All must hold:

- Clear entry condition expressed on a **closed** `{EXECUTION_TF}` candle.
- Defensible stop-loss at a level whose break falsifies the idea (not an arbitrary distance).
- Realistic take-profit at a level the market has already shown (swing, zone edge, measured move).
- Risk/reward at least `{MIN_RR}`.
- Intended lifetime no more than `{LIFETIME_CANDLES}` `{EXECUTION_TF}` candles; `expires_at` is set accordingly.
- Confidence at least `analysis.min_confidence_to_visualize` for a visual to be drawn.
- No duplicate of an existing position or active opportunity (tolerance `tick_size`).
- All prices snapped to `tick_size`, SL/TP on the correct sides, and clear of the broker's minimum stop distance.

## 4. Rejection

If nothing qualifies, output `NO_TRADE` with at least two concrete reasons (not "unclear market"). `NO_TRADE` is a successful outcome and must still be recorded, with `opportunities: []` and no visual.

Typical valid reasons: mid-range price with no edge, spread/liquidity unacceptable, immediate high-importance event, structure and context in conflict, insufficient bars.

## 5. Sizing and risk

- Position size derives from the distance to SL and `risk.max_risk_per_trade_pct` of the account, never from a fixed lot.
- Total concurrent risk must respect `risk.max_concurrent_risk_pct` and `risk.max_open_positions`.
- If positions or account data are unavailable: `positions_snapshot.source = "unavailable"`, no sizing number, `execution_decision` at most `analyse_only`.

## 6. Execution

Follow `Prompts/00_system/execution_policy.md`. In the default `analysis_only` mode, produce no order, no ticket, no request — only the analysis and the opportunity registration.

## 7. Write

- `State/current.json → execution`
- `State/opportunities.json`, `State/triggers.json`, `State/chart_objects.json`
- One journal record of `type: "execution"` (always, including `NO_TRADE`)
- One report from `Prompts/30_templates/report_trading.md`

## 8. Triggers to propose

`price_cross_close` at entry activation and at invalidation on `{EXECUTION_TF}`; `datetime` at the next `{EXECUTION_TF}` close; `news_event` for each high-importance event inside the opportunity's lifetime.

Return the compact trading report required by `output_contract.md`.
