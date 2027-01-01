# 11 — Add a new symbol

**Use when:** you want a second instrument (for example `EURUSD`, `GBPUSD`, `XAGUSD`) alongside `XAUUSD`.

**What it does:** clones the symbol instance only. The prompts are symbol-agnostic, so **no prompt file may be edited** — this is the scalability test of the structure.

**Expect:** a new `Symbols/<CODE>/` folder with a profile and four uninitialized state files, one line added to `Config/symbols.json`, and one entry in `MANIFEST.json`. Zero changes under `Prompts/`.

---

```
TASK: add symbol | NEW_SYMBOL: EURUSD | REFERENCE_SYMBOL: XAUUSD

Onboard a new instrument into the collection without touching any prompt.

Read first:
- README.md  (sections 6 and 7)
- MANIFEST.json  (scalability recipes)
- Config/symbols.json, Config/timeframes.json
- Symbols/XAUUSD/profile.json  (pattern to clone)
- Schemas/state.schema.json, opportunity.schema.json, trigger.schema.json, chart_objects.schema.json

Do:
1. Add the code to Config/symbols.json → symbols[] with enabled: true, folder, asset_class,
   aliases and an alias_map entry for common broker suffixes.
2. Create Symbols/EURUSD/profile.json by cloning XAUUSD and changing only:
   symbol, display_name, aliases, asset_class, quote_currency,
   contract (digits, point, tick_size, contract_size, volume_min/max/step),
   sessions, timeframes (context_timeframe, execution_timeframe),
   parameters (lifetime_candles, min_rr), news (drivers, keywords, blacklist_keywords).
   Set verified_against_broker: false and keep the verification_note.
3. Create Symbols/EURUSD/State/{current,opportunities,triggers,chart_objects}.json as
   uninitialized skeletons that validate against the schemas
   (data_status "uninitialized", updated_at null, empty arrays, next_*_seq 1).
4. Create Symbols/EURUSD/Journal/README.md and Symbols/EURUSD/Reports/README.md
   by copying the XAUUSD ones unchanged.
5. Add the new files to MANIFEST.json → files[] with role config/state/readme.
6. Append a CHANGELOG.md entry under a new minor version.

Constraints:
- Do NOT copy or fork any file under Prompts/. If you believe a prompt needs a change to support
  the new symbol, stop and report it as a design defect instead.
- Do NOT invent broker values. Where a value must be read from the terminal, mark it unverified.
- Do NOT copy XAUUSD state content, levels, opportunities or journal records.
- The news drivers must fit the new instrument; do not paste gold drivers into a currency pair.

Report:
- Files created and modified, with paths.
- Which values are unverified and must be read from the terminal before sizing.
- Confirmation that Prompts/, Schemas/ and Config/global.json are unchanged.
```

## Edit before sending

- `NEW_SYMBOL` and the asset-specific driver list, if you want to pre-specify it.
- Afterwards, run launcher 01 for the new symbol — its state starts `uninitialized` and needs a first cycle.
- Two symbols means two separate runs. Never both in one message.
