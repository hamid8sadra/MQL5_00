# Journal — append-only

One JSON object per line, UTF-8, LF line endings, no trailing comma, no array wrapper.

- File name: `<YYYY-MM>.jsonl`, partitioned by `created_at` in UTC.
- Schema: `Schemas/record.schema.json`.
- **Append only.** Never rewrite, reorder, deduplicate or truncate an existing line.
- A correction is a new record with `supersedes: "<record_id>"` and a reason in `payload`.
- Rotate: after `Config/global.json → retention.compress_after_months`, move the partition to `archive/` and gzip it.

## Line example (shape only — no market data implied)

```json
{"record_id":"20270104T090000Z-a1b2c3-EXECUTION-01","run_id":"20270104T090000Z-a1b2c3","seq":4,"symbol":"XAUUSD","timeframe":"H1","type":"execution","created_at":"2027-01-04T09:00:00Z","prompt_path":"Prompts/10_modules/execution_timeframe.md","prompt_version":"execution_timeframe/1.0.0","schema_version":1,"data_status":"ok","decision":"NO_TRADE","confidence":"medium","evidence_for":["<fact>"],"evidence_against":["<fact>"],"next_review_request":[{"type":"datetime","at_utc":"2027-01-04T13:00:00Z","note":"next H1 close"}],"supersedes":null,"payload":{"bias":"unknown","opportunities":[],"no_trade_reasons":["<reason>","<reason>"],"positions_snapshot":{"source":"unavailable","count":null,"items":[]},"execution_decision":"none"}}
```

Grep pattern for one symbol-month: `findstr /c:"\"type\":\"execution\"" 2027-01.jsonl`.
