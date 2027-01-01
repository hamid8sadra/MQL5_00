# History Policy

`prompt_version: history_policy/1.0.0`

Defines what is recorded, where it is recorded, and what may never be rewritten.
Supersedes the previous single-file `*_history.json` design, which could not stay append-only while also holding the current snapshot.

---

## 1. Four storage layers

| Layer | Path | Shape | Mutation |
|---|---|---|---|
| Snapshot | `Symbols/<SYM>/State/current.json` | one current state per module | atomic rewrite |
| Opportunities | `Symbols/<SYM>/State/opportunities.json` | `active[]`, `watch[]`, `closed[]` | atomic rewrite |
| Triggers | `Symbols/<SYM>/State/triggers.json` | pending/expired review triggers | atomic rewrite |
| Chart registry | `Symbols/<SYM>/State/chart_objects.json` | owned object names | atomic rewrite |
| Journal | `Symbols/<SYM>/Journal/<YYYY-MM>.jsonl` | one record per line | **append-only** |
| Reports | `Symbols/<SYM>/Reports/<ts>_<task>.md` | human narrative | write-once |
| Evidence | `Shared/news_cache/`, `Shared/calendar_cache/` | raw fetched payload | write-once per date |

Snapshots are *derived* and may be rebuilt from the journal. The journal is the source of truth and is never rewritten, truncated or reordered.

## 2. Journal record envelope

One JSON object per line. Required keys (see `Schemas/record.schema.json`):

```json
{
  "record_id": "{RUN_ID}-{TYPE}-{NN}",
  "run_id": "{RUN_ID}",
  "seq": 1,
  "symbol": "XAUUSD",
  "timeframe": "D1",
  "type": "context | news | execution | position_review | cycle_summary",
  "created_at": "2027-01-04T09:00:00Z",
  "prompt_path": "Prompts/10_modules/context_timeframe.md",
  "prompt_version": "context_timeframe/1.0.0",
  "schema_version": 1,
  "data_status": "ok | partial | uninitialized | unavailable",
  "decision": "short machine-readable decision token",
  "confidence": "low | medium | high | unknown",
  "evidence_for": [],
  "evidence_against": [],
  "next_review_request": [],
  "supersedes": null,
  "payload": {}
}
```

- `payload` is typed per `type`; free text is permitted there but only under keys ending in `_note`.
- `next_review_request` contains trigger **proposals**; `State/triggers.json` is the authority that accepts, dedupes and expires them.

## 3. What must be recorded, per type

| Type | Required payload keys |
|---|---|
| `context` | `direction`, `regime`, `zones{support[],resistance[]}`, `swings{high,low}`, `volatility{level,range_quote,range_points}`, `invalidation{bullish_break,bearish_break}` |
| `news` | `window{days_back,days_forward}`, `events[{title,provider,published_at,url,classification,importance,bias,priced_in}]`, `risk_windows[]`, `themes[]` |
| `execution` | `bias`, `opportunities[]` (or `[]` + `no_trade_reasons[]`), `positions_snapshot`, `execution_decision` |
| `position_review` | `items[{ticket_or_opportunity_id,verdict,reason}]` |
| `cycle_summary` | `modules_run[]`, `net_bias`, `state_files_written[]` |

`NO_TRADE` runs still produce a full `execution` record with `opportunities: []` and populated `no_trade_reasons[]`.

## 4. Append-only guarantees

- Never erase, edit, reorder or re-partition an existing journal line.
- A correction is a **new** record with `supersedes: "<old record_id>"` and a reason.
- Monthly partitioning: `<YYYY-MM>.jsonl` by `created_at` in UTC. A new month starts a new file.
- After `Config/global.json → retention.compress_after_months`, the partition moves to `Journal/archive/` and is gzipped. Archives are read-only.

## 5. Snapshot rebuild

`State/current.json` holds only the **latest** record per module, keyed by `last_record_id`. If a snapshot is corrupt or absent:

1. Read the journal tail for that symbol.
2. Rebuild the snapshot from the newest record per `type`.
3. Record `data_status: "partial"` and a `_note` explaining the rebuild.

## 6. Anti-duplication rules

- Before creating an opportunity, load `State/opportunities.json` and compare side, entry, SL and TP with tolerance `tick_size`. A near-identical existing opportunity is an update, not a new one.
- Before creating a chart object, load `State/chart_objects.json`. An object already registered for that opportunity id must be updated, never recreated.
- Duplicate headlines are detected by `Config/global.json → news.dedupe_key` (default the URL), not by title similarity.
