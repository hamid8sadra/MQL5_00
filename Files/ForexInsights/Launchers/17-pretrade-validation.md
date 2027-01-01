# 17 — Pre-trade validation (prepare, never send)

**Use when:** an opportunity is `active` and you are about to place it by hand, or you run the agent in `signal_only` / `order_prepared` mode and want the preconditions checked before you touch the terminal.

**What it does:** runs `execution_policy.md §3` precondition by precondition against live terminal data and produces a PASS/FAIL table plus the arithmetic you would otherwise do in your head (lot size from risk, distance to stops, cost of spread). **Nothing is sent.** `Config/global.json → execution.mode` is a ceiling and this launcher never raises it.

**Expect:** `execution_decision: "order_prepared"` with every precondition PASS, or `"none"` with the exact failed check. Under `analysis_only` you get a labelled proposal only.

---

```
TASK: execution | SYMBOL: XAUUSD | MODE_CEILING: Config/global.json execution.mode | SEND: none

Validate ONE existing opportunity against the full precondition list of
Prompts/00_system/execution_policy.md §3. Prepare, do not send.
Never place, modify or close any order or position in this run.

Target: opportunity_id = <PASTE THE OPPORTUNITY_ID>

Read:
- Config/global.json (execution block, risk block), Config/chart_style.json, Config/timeframes.json
- Symbols/XAUUSD/profile.json
- Prompts/00_system/execution_policy.md, output_contract.md, degradation_policy.md
- Symbols/XAUUSD/State/opportunities.json (the target item), current.json, triggers.json

Read live from the terminal: symbol properties, trading permission, current bid/ask, spread,
free margin, existing positions and pending orders for this symbol, and the account mode
(netting or hedging).

Check each, as PASS / FAIL / UNREADABLE with the value used:
1. Symbol validation — volume_min, volume_max, volume_step, tick_size, digits, stops level,
   freeze level, trade mode, trading permission (read now, not from the profile).
2. Price sanity — entry on the right side of the market, SL on the correct side of entry,
   TP on the correct side, both at least the minimum stop distance away, all three snapped to
   tick_size, and clear of the freeze level.
3. Risk limits — risk.max_risk_per_trade_pct, risk.max_concurrent_risk_pct with what is already
   open, risk.max_open_positions, and a defined stop-loss (risk.require_stop_loss).
4. Margin — free margin covers the computed position at the required leverage.
5. Positions known — if positions_snapshot.source is "unavailable", execution is blocked
   regardless of mode.
6. Duplication — no existing position or pending order with the same intent, and no other
   active opportunity at the same entry within tick_size.
7. Liquidity and events — not in a thin/holiday session and not inside a high-importance risk
   window, unless the opportunity carries accepts_thin_liquidity: true.

Arithmetic to show, with the numbers written out:
- risk_amount = balance × max_risk_per_trade_pct
- price_distance = |entry - stop_loss|
- volume = risk_amount / (price_distance × contract_size), then snapped DOWN to volume_step
  and clamped to volume_min..volume_max
- risk_reward realised from the actual entry/SL/TP
- spread as a fraction of the stop distance, in ticks and in percent
- if the opportunity has expired (expires_at <= now), it is FAIL, not a warning.

Output:
1. Mode ceiling read from Config/global.json. If it is analysis_only, label every number
   "PROPOSAL ONLY — mode ceiling analysis_only" and say plainly that the agent would not send.
2. The precondition table, PASS/FAIL/UNREADABLE with evidence.
3. The prepared order in plain text: symbol, side, type, volume, entry, SL, TP, magic/comment
   convention, and which broker call it corresponds to.
4. execution_decision = "order_prepared" only if every precondition passed; otherwise "none"
   plus the specific failed check. Never "order_sent".
5. What a human would still have to verify in the terminal at the moment of sending.
6. If any precondition is FAIL, the one-line reason to skip the trade.

Rules:
- No order, no modification, no close, no ticket exists after this run.
- An authorization_ref must come from the current human interaction and never carries over
  between runs, symbols or instruments; without one the maximum outcome is order_prepared.
- Never average into a loser, never size up to "make it back", never widen a stop to fit a lot.
- No account numbers, balances or tickets in the report beyond what the arithmetic needs.
- One symbol, one opportunity.

Write: one journal record: type "cycle_summary", decision "pretrade_validation", payload with the
cycle_summary keys of Prompts/00_system/history_policy.md §3 (modules_run: [],
net_bias: "unknown", state_files_written: []) plus the checks array and the computed volume.
Do NOT change opportunities.json status and do NOT draw. No report file required unless you want
one under Reports/.
```

## Edit before sending

- Replace the opportunity id. Find it with: `findstr /c:"-OPP-" Symbols\XAUUSD\State\opportunities.json`
- Add `AUTHORIZATION: <your words>` **only** if you have consciously decided to allow `order_prepared` output. Under `analysis_only` the ceiling still wins and the answer stays a proposal.
- This launcher produces no trade. If you want the agent to place it, that is a deliberate escalation of `execution.mode` plus a per-run instruction — and it is still the agent's duty to record the broker's `retcode`, not to assume a fill.
