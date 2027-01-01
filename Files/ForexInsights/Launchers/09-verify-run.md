# 09 — Verify a run followed the contract

**Use when:** right after a run you care about, before you act on anything it said.

**What it does:** audits the run's own artefacts against `output_contract.md`, `history_policy.md` and `visualization_policy.md`, and reports contract violations.

**Expect:** a pass/fail checklist plus a list of violations. The agent is asked to incriminate its own output.

---

```
TASK: verify | SYMBOL: XAUUSD | READ_ONLY: true

Audit the most recent run against the contracts. Do not fix anything, do not write files,
do not create or modify opportunities. Report only.

Read:
- Prompts/00_system/output_contract.md, history_policy.md, visualization_policy.md,
  scheduling_policy.md, degradation_policy.md
- Schemas/state.schema.json, opportunity.schema.json, trigger.schema.json,
  record.schema.json, chart_objects.schema.json
- Symbols/XAUUSD/State/*.json
- Symbols/XAUUSD/Journal/{YYYY-MM}.jsonl  (last run_id group)
- Symbols/XAUUSD/Reports/ (newest file)

Check, each as PASS / FAIL / N-A with the evidence line:

A. Envelope
1. RUN_ID present and identical across every record of this run.
2. STATUS and DATA_STATUS consistent with the reported gaps.
3. FILES_WRITTEN lists files that actually exist and were modified by this run.

B. Records
4. Each record has record_id, run_id, seq, type, created_at, prompt_path, prompt_version, schema_version.
5. record_id matches the pattern in record.schema.json and is unique in the journal.
6. The journal was appended, not rewritten: earlier lines unchanged.
7. payload contains the keys required for its type.
8. evidence_against is populated unless explicitly empty with a reason.

C. State
9. current.json parses and validates against state.schema.json.
10. updated_at changed; uninitialized state was actually replaced.
11. Every active opportunity validates against opportunity.schema.json and has expires_at.
12. No duplicate opportunity (same side, entry within tick_size).
13. Triggers validate, have status and expires_at, and at least one datetime trigger is pending.
14. No more than 12 pending triggers.

D. Visuals
15. Every chart_object has the FI_ prefix and a pattern-valid name.
16. One object set per active opportunity; no orphan object; no duplicate name.
17. No visual exists for a watch[] item or for a NO_TRADE run.

E. Honesty
18. Every price in the report is traceable to a bar or to recorded state — list any that are not.
19. No order, ticket or fill appears anywhere.
20. No file under Prompts/, Config/ or Schemas/ was modified.

Output:
- The checklist with PASS/FAIL/N-A.
- A "Violations" list: file, clause, what is wrong.
- A one-line verdict: CONTRACT_OK or CONTRACT_VIOLATED.
```

## Edit before sending

- Symbol and journal month.
- If it reports `CONTRACT_VIOLATED`, use launcher 10 for wrong values, and re-run 02 after fixing the prompt that produced the defect.
