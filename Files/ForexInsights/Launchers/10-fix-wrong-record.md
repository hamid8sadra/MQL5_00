# 10 — Correct a wrong record

**Use when:** a journal record contains a wrong or invented value, a duplicated entry, or a mis-timed decision.

**What it does:** appends a **correction record** that supersedes the faulty one. Nothing is deleted and nothing is rewritten — the journal is append-only by design, so an error stays visible next to its correction.

**Expect:** a new record with `supersedes: "<old record_id>"`, a reason, and the corrected payload. The old line is untouched.

---

```
TASK: correction | SYMBOL: XAUUSD

A record in Symbols/XAUUSD/Journal/{YYYY-MM}.jsonl is wrong and must be superseded.
Supersede it with a new record. Do NOT edit, delete or reorder the existing line.

Read:
- Prompts/00_system/history_policy.md, output_contract.md
- Schemas/record.schema.json
- Symbols/XAUUSD/Journal/{YYYY-MM}.jsonl
- Symbols/XAUUSD/State/current.json, opportunities.json

Target: record_id = <PASTE THE RECORD_ID>
Defect: <WHAT IS WRONG, e.g. "entry price 3568.52 does not match any closed H1 bar close">

Do:
1. Quote the faulty line verbatim in your answer.
2. State the defect and its class:
   invented_data | wrong_bar | wrong_direction | duplicate | stale | arithmetic | schema
3. Establish the correct value from closed-candle data only. If the correct value cannot be
   established, write "unknown" — do not guess a replacement.
4. Append one correction record:
   - type: same as the superseded record
   - supersedes: "<old record_id>"
   - new record_id with a new run_id and the next seq
   - payload: corrected values, plus payload.correction_note explaining what changed and why
   - data_status: "partial" if the rest of the context is uncertain
5. Update State/ only where the corrected record is the latest for its module.
6. If the defect was an invented price, also:
   - close or invalidate any opportunity that depended on it,
   - remove or archive its chart object and update chart_objects.json,
   - add an entry to evidence_against in the next cycle's record.

Do not: rewrite history, hide the error, reuse the old record_id, or fabricate a replacement value.
```

## Edit before sending

- Replace the target `record_id` and describe the defect concretely.
- Find the id with: `findstr /c:"record_id" Symbols\XAUUSD\Journal\{YYYY-MM}.jsonl`
- If the defect came from a prompt or config, also fix that file and bump its `prompt_version` and `CHANGELOG.md` — otherwise the next run reproduces the same error.
