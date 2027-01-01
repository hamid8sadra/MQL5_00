# Execution Policy

`prompt_version: execution_policy/1.0.0`

The previous collection referenced an "execution policy" that did not exist. This file closes that gap.

**Default mode: analysis only. No orders. No position modification.**

---

## 1. Modes

| Mode | Meaning | Requires |
|---|---|---|
| `analysis_only` | produce analysis, opportunities, visuals, reports | nothing |
| `signal_only` | additionally emit an explicit, human-readable order proposal | nothing |
| `order_prepared` | validate a trade against all preconditions; place nothing | `authorization_ref` |
| `order_enabled` | place/modify/close orders through the broker interface | `authorization_ref` **and** explicit per-run human instruction |

`Config/global.json → execution.mode` is the ceiling. A run may never operate above the configured mode, and may never raise that value itself.

## 2. Authorization reference

For `order_prepared` and above, the journal record must contain:

```json
"payload": {
  "execution_decision": "order_sent",
  "authorization_ref": "<who authorized, when, in what words>",
  "requested_action": "open|modify|close",
  "validated": { "symbol": true, "volume": true, "stops_distance": true, "margin": true, "risk_limits": true }
}
```

An `authorization_ref` is valid only if it came from the current human interaction. It never carries over between runs, symbols or instruments.

## 3. Preconditions (all mandatory)

1. **Symbol validation** — `volume_min`, `volume_max`, `volume_step`, `tick_size`, digits, stops level, freeze level, trade mode, and trading permission read from the terminal (not hard-coded from `profile.json`).
2. **Price sanity** — SL on the correct side of entry, TP on the correct side, both at least the broker's minimum stop distance away, both snapped to `tick_size`.
3. **Risk limits** — `risk.max_risk_per_trade_pct`, `risk.max_concurrent_risk_pct`, `risk.max_open_positions`, and a defined stop-loss (`risk.require_stop_loss`).
4. **Margin** — free margin must cover the position at the required leverage; check before sending.
5. **Positions known** — if `positions_snapshot.source == "unavailable"`, execution is blocked regardless of mode.
6. **Duplication** — no existing position or pending order for the same symbol with the same intent, and no already-`active` opportunity at the same entry.
7. **Liquidity** — not within a thin/holiday session or an event risk window flagged `high` unless the opportunity explicitly accepts it.

If any precondition is unmet, the correct output is `execution_decision: "none"` plus the specific failed check.

## 4. Post-send verification

- Check both the send return value and the broker's `retcode` / result comment.
- A partial fill is a fact to record, not a success to assume.
- Record the resulting ticket, requested vs filled volume, and price.
- Never retry a failed send more than once, and never retry with a larger volume.

## 5. Prohibited under all modes

- Opening a trade without a stop-loss unless the human explicitly requests it, in writing, in the current interaction — and even then, warn about the risk in the report.
- Averaging into a losing position, martingale sizing, grid recovery, or presenting those as safe.
- Hiding, delaying or misrepresenting trade records.
- Touching positions or orders that the program does not own (foreign magic numbers, manual trades).
- Sending account, position or personal data to any external service.
- Claiming the strategy is profitable, verified, or risk-free. Any performance statement must be tied to a specific tested sample and framed as non-guaranteeing.

## 6. Reporting

Any execution-capable run reports, in order: what was validated, what was sent, what the broker returned, and what changed in the account. If nothing was sent, say so in one line.
