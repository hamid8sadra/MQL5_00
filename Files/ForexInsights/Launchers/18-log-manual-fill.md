# 18 — Log a fill you made by hand

**Use when:** you executed a trade yourself in the terminal — from an opportunity the agent produced, or on your own — and the state files still say nothing is open. Until this is written down, every later run analyses a book that does not exist.

**What it does:** reads the actual position from the account, records the facts (no interpretation, no advice), links it to an opportunity if it genuinely matches, updates `positions_snapshot`, and adds the triggers that will make later runs notice the position changing.

**Expect:** `payload.items[]` with the real ticket and fill facts, a corrected `positions_snapshot`, and a `position_change` trigger — plus an explicit statement of what is unmanaged.

---

```
TASK: position_review | SYMBOL: XAUUSD | RECORD_MANUAL_FILL: true | READ_ONLY: false

Record a position that was opened manually in the terminal, so that state and journal match the
account. Record facts only. No market view, no new opportunity, no entry idea, no order,
no modification of the position.

Target, if known: ticket = <TICKET or leave blank to take every open position on this symbol>

Read:
- Prompts/10_modules/position_review.md
- Prompts/00_system/execution_policy.md (§5: never touch positions you do not own)
- Prompts/00_system/history_policy.md, output_contract.md, degradation_policy.md
- Config/global.json (risk block)
- Symbols/XAUUSD/profile.json
- Symbols/XAUUSD/State/opportunities.json, current.json, chart_objects.json

Then read from the account: every open position and pending order for this symbol — ticket,
type, volume, open price, open time, current SL, current TP, magic number, comment.

Do:
1. If account data is unavailable: set positions_snapshot.source = "unavailable", write nothing
   about a position, and say that the book is unknown. Never assume flat, never assume open.
2. For each position found, record the facts exactly as the terminal reports them. Do not
   reconstruct them from memory, from the journal, or from what should have happened.
3. Match it to an opportunity when, and only when, side, symbol and entry agree within
   tick_size. Record the matched opportunity id. A near miss is stated as a near miss and
   remains unmatched — do not attach a position to an idea it does not belong to.
4. Positions with unknown origin (foreign magic, no matching opportunity, manual entry):
   verdict "unmanaged", requires_authorization true, and leave them completely alone.
5. Flag, without acting: no stop-loss present (risk.require_stop_loss is true), SL on the wrong
   side, SL or TP not snapped to tick_size, position size implying more than
   risk.max_risk_per_trade_pct of the account, or total concurrent risk above
   risk.max_concurrent_risk_pct. These are warnings for you, not instructions to modify anything.
6. Update State/current.json → position_review and → execution.positions_snapshot from the
   account. Do NOT change any opportunity's status: state has no "executed" status, and an
   opportunity that became a position stays as the analysis recorded it.
7. Triggers: ensure one position_change trigger (scope: any) is pending, and one datetime
   trigger before the next session open. Do not duplicate existing ones.
8. Chart: if a visual exists for the matched opportunity, leave it. If none exists and the
   opportunity is active, say so — do not create one from this launcher.

Rules:
- Estimating a fill price, a commission or a swap is forbidden; unreadable fields are "unknown".
- Never print the account number or balance; a ticket is allowed because the journal needs it.
- This launcher never modifies or closes anything. Closing is execution and needs an
  authorization_ref from the current interaction.

Deliver:
1. Each position: ticket, side, volume, open price, open time (UTC), SL, TP, origin.
2. Match result per position: opportunity id or "unmatched".
3. Warnings from step 5, or "none".
4. positions_snapshot before/after (count only).
5. One line answering: does the recorded book now match the terminal? YES/NO.

Write: State/current.json, State/triggers.json, one journal record of type "position_review"
with payload.items[], and one report from Prompts/30_templates/report_trading.md if the position
changes anything material. Append to the journal; never rewrite it.
```

## Edit before sending

- Symbol, and the ticket if you know it.
- Run this the same day you take a manual trade. A book that disagrees with the account is the single most common way the analysis starts lying — quietly, and in the direction you prefer.
- If you also want the agent's opinion on the position, run launcher 05 afterwards. Keeping "record the fact" and "judge the fact" in separate runs is what keeps the journal honest.
