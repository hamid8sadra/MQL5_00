# 16 — Verify the symbol profile against the broker

**Use when:** before the first sizing decision, after a broker or account change, after an account migration, or when you have added a symbol with launcher 11 — every profile ships with `contract.verified_against_broker: false`, and that flag has to be earned by reading the terminal, not by trusting the file.

**What it does:** reads the live symbol properties from MetaTrader, compares them field by field with `profile.json → contract` and `chart`, reports every difference, and updates only the values it actually read.

**Expect:** a comparison table with MATCH / DIFFERS / UNREADABLE per field, `verified_against_broker: true` only if **every** contract field was read, and a list of what still cannot be trusted.

---

```
TASK: profile verification | SYMBOL: XAUUSD | READ_ONLY: false

Verify Symbols/XAUUSD/profile.json against the values the terminal actually reports for this
broker account. This is a data-plumbing check, not an analysis. No market view, no opportunity,
no entry price, no order.

Read:
- Symbols/XAUUSD/profile.json
- Config/symbols.json (canonical code, aliases, alias_map — resolve the broker suffix here)
- Config/timeframes.json
- Prompts/00_system/degradation_policy.md (§2, the "unavailable" rules)

Then read from the terminal, for the real instrument behind this code:
digits, point, tick_size, contract_size, volume_min, volume_max, volume_step,
stops level (minimum stop distance), freeze level, spread (current, and typical if available),
trade mode, trading permission for this account, and the session/quote hours.

Compare, per field: profile value | terminal value | MATCH / DIFFERS / UNREADABLE.

Do:
1. Show the table first, before changing anything.
2. Update profile.json only for fields you actually read from the terminal.
   Never invent a value, never copy a value from another symbol or another broker,
   never "round to something reasonable".
3. Set contract.verified_against_broker to true ONLY if every contract field above was read.
   Otherwise leave it false and keep verification_note, with one added line naming the fields
   that are still planning defaults.
4. Check the timeframes: context_timeframe and execution_timeframe must exist in
   Config/timeframes.json roles, and execution must not be longer than context.
   Report a mismatch; do not silently change the timeframes.
5. Check chart.chart_timeframe against chart_style.constraints.chart_timeframe_must_equal
   and say whether the chart can satisfy it.
6. Note anything else the terminal contradicts in the profile (asset_class, quote_currency,
   thin_periods assumptions).

Rules:
- Never print an account number, balance, equity, position or ticket. Verification needs symbol
  properties only.
- If the symbol is not visible in Market Watch or is unavailable for this account, stop and
  report it; do not fall back to another suffix silently.
- Do not edit Prompts/, Config/ or Schemas/. Only Symbols/XAUUSD/profile.json.
- One symbol only.

Deliver:
1. The comparison table.
2. The exact edits made to profile.json (field: old -> new), or "no edit needed".
3. verified_against_broker: true/false, and if false, which fields block it.
4. Any field a later sizing decision must still ask the terminal for at trade time, even when
   the profile is verified — a snapshot is not a guarantee at the moment of sending.

Write: Symbols/XAUUSD/profile.json and one journal record: type "cycle_summary",
decision "profile_verification", payload with the cycle_summary keys of
Prompts/00_system/history_policy.md §3 (modules_run: [], net_bias: "unknown",
state_files_written) plus {verified_fields, differing_fields, unreadable_fields,
verified_against_broker}. No report file required.
```

## Edit before sending

- Symbol only.
- Repeat this after any broker-side change: contract size, tick size and stops level are the three values that silently turn a correct analysis into a wrong lot size.
- A verified profile still does not authorize trading: it only means the file matches the terminal today.
