# 08 — Explain the last decision

**Use when:** the last run said `NO_TRADE` (or made a call you disagree with) and you want to see the reasoning that was actually recorded — not a fresh opinion.

**What it does:** a **read-only** reconstruction from the journal. It must not re-analyse, must not change any decision, and must not write state.

**Expect:** the recorded evidence, the trigger chain, and a clear statement of what would change the answer. No new price levels unless they were recorded.

---

```
TASK: explain | SYMBOL: XAUUSD | READ_ONLY: true

Reconstruct the last run from the files. Do not perform a new analysis.
Do not write any file, do not modify state, do not draw, do not create opportunities.

Read:
- Symbols/XAUUSD/Journal/{YYYY-MM}.jsonl  (the last complete run_id group)
- Symbols/XAUUSD/State/current.json
- Symbols/XAUUSD/State/opportunities.json
- Symbols/XAUUSD/State/triggers.json
- Prompts/00_system/output_contract.md, scheduling_policy.md

Explain, using only what is recorded:
1. When the run happened and which trigger caused it (or "manual").
2. What each module concluded, one line each, in the order they ran.
3. The execution decision and the exact evidence_for / evidence_against recorded.
4. Which confidence was assigned and which gate it passed or failed
   (analysis.min_risk_reward, min_confidence_to_visualize, risk.*, liquidity).
5. The trigger chain: which pending trigger fired, which were proposed, which were accepted.
6. If NO_TRADE: the recorded reasons, and whether each one is a fact or an interpretation.
7. What price or condition the record says would change the decision.

Rules:
- If a fact is not in the journal or state, say "not recorded" rather than reasoning it out.
- Do not present hindsight as the original reasoning.
- Do not give a new trading opinion. This task is archaeology.
```

## Edit before sending

- To target a specific run, add `RUN_ID: <id from the envelope>`.
- To compare two runs, add `COMPARE_WITH: <run_id>` and ask for what changed between them.
- This is the launcher that tells you whether your agent is reasoning or improvising.
