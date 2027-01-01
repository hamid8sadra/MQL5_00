# 06 — News and event risk only

**Use when:** before a session with scheduled data, or when you suspect an event has changed the picture.

**What it does:** executes `news_intelligence` only. Produces risk windows and classified items. No structure, no entries.

**Expect:** `calendar_status: ok` or `unavailable`; events classified `confirmed / commentary / speculation`; risk windows with UTC times; or an explicit statement that event times could not be verified.

---

```
TASK: news | SYMBOL: XAUUSD | REASON: manual request

Execute Prompts/10_modules/news_intelligence.md only.

Read: Config/global.json (news block) → Symbols/XAUUSD/profile.json (news drivers, keywords, blacklist)
→ Prompts/00_system/core.md, degradation_policy.md, history_policy.md
→ Shared/news_cache/ (already-fetched items, for de-duplication)
→ Symbols/XAUUSD/State/current.json (news block)

Windows from Config/global.json, not hard-coded. De-duplicate by URL, not by title.
Respect profile.news.blacklist_keywords (gold-mining equities are not gold news).

For every item, classify:
- confirmed / commentary / speculation
- importance: low / medium / high
- bias for XAUUSD: bullish / bearish / neutral / unclear
- priced in: yes / no / unknown, with a one-clause reason

Never assume positive news equals a bullish reaction.
Never invent an event date or time. If the calendar is unavailable, set
calendar_status = "unavailable" and say the event risk is unquantified.

Deliver:
1. Data gaps, or "none".
2. New items only, with source and UTC time.
3. Themes that changed since the last news record (or "no change").
4. Risk windows: start_utc, end_utc, event, importance.
5. What is confirmed vs expectation vs speculation.
6. Net implication for XAUUSD, stated without directional certainty.

Write: current.json news block, Shared/news_cache/<date>_XAUUSD.json, one news record, one report.
Append to the journal. Do not re-transcribe unchanged headlines.
```

## Edit before sending

- Symbol. For a non-gold symbol, the drivers come from that symbol's profile — do not paste gold drivers in.
- If you only need "is there an event in the next 6 hours", add: `Answer in one line: any high-importance event within 6 hours? YES/NO + UTC time.`
