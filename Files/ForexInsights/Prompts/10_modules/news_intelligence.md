# Module — News and Event Intelligence

`prompt_version: news_intelligence/1.0.0`

Role: collect, classify and time-stamp information that can move `{SYMBOL}`, and expose the risk windows that constrain `{EXECUTION_TF}` trading.
Cross-cutting module: it is **not** a timeframe and produces no entries.

---

## 1. Read first

1. `Config/global.json → news`
2. `Symbols/{SYMBOL}/profile.json → news` (`drivers[]`, `keywords[]`, `blacklist[]`)
3. `Prompts/00_system/core.md`, `output_contract.md`, `degradation_policy.md`, `history_policy.md`
4. `Shared/news_cache/` (already-fetched items — dedupe against these)
5. `Symbols/{SYMBOL}/State/current.json → news`

## 2. Windows

- Published news: last `news.lookback_days` days.
- Scheduled events: next `news.lookahead_days` days.
- Both windows are configurable; never hard-code them. Holiday weeks reduce effective coverage — say so rather than padding the list.
- Maximum `news.max_items` items; dedupe by `news.dedupe_key`.

## 3. Coverage

1. Published items matching `profile.news.keywords[]`, at most `max_items`.
2. Upcoming scheduled events from the economic calendar, if the calendar source is available.
3. The `profile.news.drivers[]` list for this symbol (e.g. for a USD-quoted metal: central-bank policy, inflation, employment, growth, real yields, the USD itself, official-sector demand, geopolitical risk). The driver list comes from the profile, not from this prompt.
4. Cross-asset context only where it is a documented driver for this symbol.

## 4. Classification (mandatory per item)

- `classification`: `confirmed` (published data, official statement, scheduled release) · `commentary` (forecast/analysis article) · `speculation` (opinion, unnamed sources).
- `importance`: `low | medium | high`.
- `bias`: `bullish | bearish | neutral | unclear` for `{SYMBOL}` — never confuse "positive news" with "bullish price".
- `priced_in`: `yes | no | unknown` — state the reasoning in one clause.

Forecast articles are `commentary` by definition. A headline is not evidence of direction.

## 5. Scheduling integrity

- For each scheduled event record `scheduled_at` in UTC. If the calendar is unavailable, `calendar_status: "unavailable"`, no invented times, and say the risk is unquantified.
- Emit `risk_windows[]` for high-importance events: `{start_utc, end_utc, event_id, importance}` with width `news.elevated_risk_window_minutes` before and after.
- Distinguish clearly: verified fact, market expectation, and speculation.

## 6. Deduplication

- Store raw items once in `Shared/news_cache/<YYYY-MM-DD>_<SYMBOL>.json` (write-once per date, append new items only).
- The journal record carries only **interpretation and change**: new items, changed themes, changed risk windows. Do not re-transcribe unchanged headlines.
- If the theme set is unchanged, say `no_change` and record the review time only.

## 7. Boundaries

- No entry, SL, TP, opportunity or visual.
- No claim that an event "will" move price in one direction.
- Do not treat an unscheduled headline as confirmed until a second reputable source or an official statement exists — mark it `speculation`.

## 8. Write

- `State/current.json → news`
- `Shared/news_cache/<date>_<SYMBOL>.json`, `Shared/calendar_cache/<YYYY-MM>.json` (if fetched)
- One journal record of `type: "news"`
- One report from `Prompts/30_templates/report_news.md`

## 9. Triggers to propose

`news_event` for each high-importance event inside the lookahead window; `datetime` before the next major session; `price_cross_close` only where a level is explicitly tied to an event reaction.

Return only relevant, changed findings.
