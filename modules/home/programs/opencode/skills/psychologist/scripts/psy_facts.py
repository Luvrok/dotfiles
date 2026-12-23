#!/usr/bin/env python3
"""Look up a psychology term on Russian and English Wikipedia.

Usage:
    psy_facts.py "термин"
    psy_facts.py --json "термин"
    psy_facts.py --no-cache "термин"

No third-party dependencies. Cached under ~/.cache/opencode-psy for 7 days;
stale cache is used if the network is unavailable.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

UA = "holocron-psy/1.0 (local OpenCode term verification)"
CACHE_DIR = Path.home() / ".cache" / "opencode-psy"
CACHE_TTL = 7 * 24 * 3600
NO_CACHE = False

WIKI_API = {
    "ru": "https://ru.wikipedia.org/w/api.php",
    "en": "https://en.wikipedia.org/w/api.php",
}
WIKIDATA_API = "https://www.wikidata.org/w/api.php"


def retry_delay(headers, attempt: int) -> float:
    value = headers.get("Retry-After") if headers else None
    if value:
        try:
            return min(float(value), 30.0)
        except ValueError:
            pass
    return min(2 ** (attempt + 1), 20)


def api_get(endpoint: str, params: dict) -> dict:
    params = {**params, "format": "json", "formatversion": 2}
    url = endpoint + "?" + urllib.parse.urlencode(params)
    cache_file = CACHE_DIR / (hashlib.sha256(url.encode("utf-8")).hexdigest() + ".json")
    cached = None
    if not NO_CACHE:
        try:
            if cache_file.exists():
                cached = json.loads(cache_file.read_text(encoding="utf-8"))
                if time.time() - cache_file.stat().st_mtime < CACHE_TTL:
                    return cached
        except (OSError, json.JSONDecodeError):
            cached = None

    last_error = None
    for attempt in range(5):
        req = urllib.request.Request(url, headers={"User-Agent": UA})
        try:
            with urllib.request.urlopen(req, timeout=20) as resp:
                raw = resp.read()
            data = json.loads(raw.decode("utf-8"))
            if "error" in data:
                raise RuntimeError(data["error"].get("info", "API error"))
            if not NO_CACHE:
                try:
                    CACHE_DIR.mkdir(parents=True, exist_ok=True)
                    cache_file.write_text(json.dumps(data), encoding="utf-8")
                except OSError:
                    pass
            time.sleep(1.0)
            return data
        except (urllib.error.URLError, TimeoutError, json.JSONDecodeError, RuntimeError) as e:
            last_error = e
            if isinstance(e, urllib.error.HTTPError):
                if e.code not in (429, 500, 502, 503, 504):
                    break
                delay = retry_delay(e.headers, attempt)
            else:
                delay = retry_delay({}, attempt)
            if attempt < 4:
                time.sleep(delay)

    if cached is not None:
        return cached
    raise RuntimeError(str(last_error) if last_error else "request failed")


def has_cyrillic(text: str) -> bool:
    return bool(re.search(r"[А-Яа-яЁё]", text))


def fetch_page(lang: str, title: str) -> dict | None:
    data = api_get(
        WIKI_API[lang],
        {
            "action": "query",
            "titles": title,
            "redirects": 1,
            "prop": "extracts|pageprops|info",
            "exintro": 1,
            "explaintext": 1,
            "exlimit": 1,
            "inprop": "url",
        },
    )
    pages = data.get("query", {}).get("pages", [])
    if not pages:
        return None
    page = pages[0]
    if page.get("missing") or not page.get("extract"):
        return None
    return {
        "title": page.get("title", title),
        "url": page.get("fullurl")
        or f"https://{lang}.wikipedia.org/wiki/{urllib.parse.quote(page.get('title', title).replace(' ', '_'))}",
        "extract": page["extract"],
        "qid": page.get("pageprops", {}).get("wikibase_item"),
    }


def lookup(lang: str, query: str, allow_search: bool = True) -> dict | None:
    page = fetch_page(lang, query)
    if page:
        return page
    if not allow_search:
        return None
    data = api_get(
        WIKI_API[lang],
        {
            "action": "query",
            "list": "search",
            "srsearch": query,
            "srlimit": 1,
            "srnamespace": 0,
        },
    )
    hits = data.get("query", {}).get("search", [])
    if not hits:
        return None
    return fetch_page(lang, hits[0]["title"])


def sitelinks(qid: str) -> dict[str, str]:
    data = api_get(
        WIKIDATA_API,
        {
            "action": "wbgetentities",
            "ids": qid,
            "props": "sitelinks",
            "sitefilter": "ruwiki|enwiki",
        },
    )
    entity = data.get("entities", {}).get(qid, {})
    out = {}
    for site, info in entity.get("sitelinks", {}).items():
        if site == "ruwiki":
            out["ru"] = info.get("title", "")
        elif site == "enwiki":
            out["en"] = info.get("title", "")
    return out


def shorten(text: str, limit: int = 750) -> str:
    text = re.sub(r"\s+", " ", text).strip()
    if len(text) <= limit:
        return text
    cut = text[:limit]
    m = list(re.finditer(r"[.!?](?:\s|$)", cut))
    if m and m[-1].end() > limit * 0.45:
        return cut[: m[-1].end()].rstrip() + " …"
    return cut.rstrip() + "…"


def lookup_term(query: str) -> dict:
    query = re.sub(r"\s+", " ", query).strip()
    if not query:
        raise RuntimeError("empty term")
    cyr = has_cyrillic(query)
    primary, secondary = ("ru", "en") if cyr else ("en", "ru")
    results: dict[str, dict] = {}

    page = lookup(primary, query)
    if page:
        results[primary] = page
        if page.get("qid"):
            links = sitelinks(page["qid"])
            other_title = links.get(secondary)
            if other_title:
                other = fetch_page(secondary, other_title)
                if other:
                    results[secondary] = other
    if secondary not in results:
        other = lookup(secondary, query, allow_search=not cyr)
        if other:
            results[secondary] = other
    return {"term": query, "results": results}


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Fetch Russian and English Wikipedia summaries for a psychology term."
    )
    parser.add_argument("term", help="term to verify, Russian or English")
    parser.add_argument("--json", action="store_true", help="print JSON")
    parser.add_argument("--no-cache", action="store_true", help="ignore the local API cache")
    args = parser.parse_args()
    global NO_CACHE
    NO_CACHE = args.no_cache
    try:
        out = lookup_term(args.term)
    except RuntimeError as e:
        print(f"ERROR: {e}")
        return 1
    if not out["results"]:
        print(f"NOT FOUND: {out['term']}")
        return 1
    if args.json:
        print(json.dumps(out, ensure_ascii=False, indent=2))
        return 0
    for lang, label in (("ru", "RU"), ("en", "EN")):
        page = out["results"].get(lang)
        if not page:
            continue
        print(f"{label}: {page['title']}")
        print(f"URL: {page['url']}")
        print(shorten(page["extract"]))
        print()
    print("Source: Wikipedia API (ru/en). Not a clinical guideline.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
