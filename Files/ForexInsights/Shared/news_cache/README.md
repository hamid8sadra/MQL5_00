# news_cache

Write-once daily headline cache, one file per symbol per date: `<YYYY-MM-DD>_<SYMBOL>.json`.

Schema shape: see `Shared/README.md`. Titles are stored verbatim; classification is recorded but the raw text is never altered.

Retention: `Config/global.json → retention.news_cache_days_online`.
