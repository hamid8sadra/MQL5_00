# Shared — write-once evidence caches

Raw, unedited payloads exactly as fetched. Nothing here is analysed, summarised or corrected.

Purpose: keep evidence separable from interpretation so that a later run can re-check what was actually known at the time, and so that the journal never has to re-transcribe unchanged headlines.

## Rules

- Write once per key. Re-fetching the same key appends only genuinely new items.
- Never edit an existing cache file; add a new dated file instead.
- Never delete outside `retention.news_cache_days_online`.
- Analysis output must never be written here.

## Layout

| Folder | File pattern | Content |
|---|---|---|
| `news_cache/` | `<YYYY-MM-DD>_<SYMBOL>.json` | published headlines + provider + url + published_at + fetched_at |
| `calendar_cache/` | `<YYYY-MM>.json` | scheduled events + event_id + scheduled_at + importance + currency |

Cache item shape:

```json
{
  "fetched_at": "…Z",
  "symbol": "XAUUSD",
  "items": [
    {
      "title": "<verbatim>",
      "provider": "<verbatim>",
      "url": "<canonical url>",
      "published_at": "…Z",
      "classification": "confirmed|commentary|speculation",
      "importance": "low|medium|high",
      "bias": "bullish|bearish|neutral|unclear",
      "priced_in": "yes|no|unknown",
      "matched_keyword": "<keyword from profile.news.keywords>"
    }
  ]
}
```
