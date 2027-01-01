# Module — Position and Opportunity Review

`prompt_version: position_review/1.0.0`

Role: audit what is already open or pending **before** any new idea is considered.
The previous collection asked the execution prompt to "evaluate existing positions" but gave no procedure and no fallback when account data was missing. This module fixes both.

---

## 1. Read first

1. `Symbols/{SYMBOL}/profile.json`
2. `Prompts/00_system/core.md`, `execution_policy.md`, `degradation_policy.md`, `output_contract.md`
3. `Symbols/{SYMBOL}/State/opportunities.json`, `triggers.json`, `chart_objects.json`
4. Account positions and pending orders, if the account source is available

## 2. Source integrity

- If positions are unavailable: `positions_snapshot = { "source": "unavailable", "count": null, "items": [] }`.
  Record it as a data gap. Never assume flat, never assume the last known state is current.
  With `risk.block_new_trades_when_positions_unknown = true`, no new opportunity may be marked `active`.
- If available, read the actual ticket, symbol, type, volume, open price, SL, TP and profit — do not reconstruct them from memory of a prior run.

## 3. Procedure

For each open position or pending order owned by the program:

1. Identify the opportunity id it came from (via `chart_object` or magic/ticket recorded in the journal).
2. Re-test the entry rationale against current closed-candle evidence.
3. Compare the current SL/TP with the structure: is the invalidation still where it was?
4. Classify: `hold` · `tighten_stop` · `take_partial` · `close_invalidated` · `close_expired` · `unmanaged` (no matching opportunity, unknown origin).
5. State the reason in one clause, tied to evidence.

For each opportunity in `active[]` and `watch[]`:

| Situation | Action |
|---|---|
| Rationale intact, entry not reached | keep `active`; refresh `expires_at` only if the structure still justifies it |
| Invalidation level broken on a close | `invalidated`; remove/archive the visual |
| `expires_at` passed | `expired` |
| Entry reached, no position | note `missed_entry`; do not chase |
| Superseded by a better setup | `superseded`, with the replacement id |

## 4. Boundaries

- Modify nothing without an authorization reference (`execution_policy.md`). Reviewing is analysis; closing is execution.
- Never touch positions whose origin is unknown or that belong to a human. Report them as `unmanaged` and leave them alone.
- Never close a position merely to free margin for a new idea.

## 5. Write

- `State/current.json → position_review` (latest verdicts)
- Updated `State/opportunities.json` statuses
- One journal record of `type: "position_review"` with `payload.items[]`
- Chart registry updates for any removed visual

## 6. Output

`items[]`: `{ "ticket_or_opportunity_id", "verdict", "reason", "recommended_action", "requires_authorization" }`

If nothing is open and nothing is pending, output `items: []` with the single note `nothing_open`.
