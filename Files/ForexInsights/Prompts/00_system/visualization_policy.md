# Visualization Policy

`prompt_version: visualization_policy/1.0.0`

Replaces the previously hard-coded "rectangle on the H1 chart, 25 H1 candles" rule. Every dimension is now parameterised:

| Token | Meaning |
|---|---|
| `{EXECUTION_TF}` | chart timeframe the visual is drawn on |
| `{LIFETIME_CANDLES}` | rectangle width, in `{EXECUTION_TF}` candles |
| `{SYMBOL}` | instrument prefix in the object name |

Style values come from `Config/chart_style.json`. Object names follow `Config/chart_style.json → name_pattern`.

---

## 1. When a visual is allowed

Draw a visual **only** for an opportunity that is `status: "active"` in `Symbols/<SYM>/State/opportunities.json`, i.e.:

- the setup is actionable at the current price,
- entry, stop-loss and take-profit are all defined by closed-candle evidence,
- risk/reward is at least `{MIN_RR}`,
- confidence is at least `Config/global.json → analysis.min_confidence_to_visualize`,
- the market is not flagged thin/holiday unless the opportunity explicitly carries `accepts_thin_liquidity: true`.

Forbidden: hypothetical scenarios, "watch" ideas, anything in `opportunities.watch[]`, or a visual with a missing SL or TP. `NO_TRADE` produces **no** visual.

## 2. Geometry

Anchor time = the `{EXECUTION_TF}` candle open time of the intended entry bar. Width = `{LIFETIME_CANDLES}` `{EXECUTION_TF}` candles.

- Vertical bounds: `min(entry, sl, tp)` to `max(entry, sl, tp)`, extended by `0.1 × (tp - sl)` padding on each side, snapped to `tick_size`.
- Two regions only, never more:
  - **profit region**: `entry → tp`
  - **loss region**: `entry → sl`
- BUY: profit above entry, loss below entry.
- SELL: profit below entry, loss above entry.
- Colours: `chart_style.rectangle.profit_color` / `loss_color`. The two regions must be visually distinguishable; do not use two shades of the same hue.

## 3. Objects

- One rectangle per region, or one rectangle object per region pair depending on terminal capability — but exactly **two visual areas** and exactly **one entry line** per opportunity.
- Entry line: `chart_style.entry_line`, spanning the same anchor/width, labelled `<name>_entry`.
- All objects carry the `FI` prefix (`chart_style.object_prefix`). Never touch, modify or delete objects without that prefix.
- Never create two objects with the same name. Look up `State/chart_objects.json` first.

## 4. Identifier and registry

Object name: `{PREFIX}_{SYMBOL}_{TF}_{YYYYMMDDHHMM}_{SIDE}` (see `chart_style.name_example`).
Register every created object in `State/chart_objects.json`:

```json
{ "object_name": "FI_XAUUSD_H1_20270105T0900_BUY",
  "symbol": "XAUUSD",
  "timeframe": "H1",
  "kind": "rectangle_profit | rectangle_loss | entry_line",
  "opportunity_id": "XAUUSD-OPP-0001",
  "created_at": "2027-01-05T09:00:00Z",
  "status": "active | archived | removed" }
```

## 5. Update and removal

| Opportunity status | Visual action |
|---|---|
| `active`, unchanged | leave as is; do not redraw each run |
| `active`, SL/TP/entry revised | update coordinates in place, keep the name, note the change in the record |
| `hit_tp` / `hit_sl` / `expired` / `invalidated` | delete the live objects **or** move them to an archive layer if `chart_style.constraints`/`global.chart.archive_invalidated_visuals` is true; set registry `status` accordingly |
| `superseded` | remove the visual; the replacement gets its own name |

Never delete a visual whose registry entry is missing — investigate and record it as an orphan instead.

## 6. Hygiene

- Keep `global.chart.max_owned_objects` or fewer owned objects; archive the oldest inactive ones first.
- On `OnDeinit`-equivalent cleanup, remove only objects recorded in `chart_objects.json` for that symbol.
- If the chart is not on `{EXECUTION_TF}`, do not silently draw on another timeframe — record `chart_tf_mismatch` and either switch the chart timeframe explicitly or skip drawing.
