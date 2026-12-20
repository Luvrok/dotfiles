#!/usr/bin/env python3
"""Fetch and verify biographical facts from Wikidata and English Wikipedia.

Usage:
    wiki_facts.py "Name"
    wiki_facts.py --json "Name"
    wiki_facts.py --check note.md

No third-party dependencies.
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
from datetime import date, datetime, timezone
from pathlib import Path

UA = "holocron-facts/1.0 (local Obsidian note verification)"
WIKIDATA_API = "https://www.wikidata.org/w/api.php"
WIKIPEDIA_API = "https://en.wikipedia.org/w/api.php"
CACHE_DIR = Path.home() / ".cache" / "opencode-facts"
CACHE_TTL = 24 * 3600
NO_CACHE = False

MONTHS_RU = [
    "январь",
    "февраль",
    "март",
    "апрель",
    "май",
    "июнь",
    "июль",
    "август",
    "сентябрь",
    "октябрь",
    "ноябрь",
    "декабрь",
]
MONTHS_RU_GEN = [
    "января",
    "февраля",
    "марта",
    "апреля",
    "мая",
    "июня",
    "июля",
    "августа",
    "сентября",
    "октября",
    "ноября",
    "декабря",
]
MONTHS_EN = {
    "january": 1,
    "february": 2,
    "march": 3,
    "april": 4,
    "may": 5,
    "june": 6,
    "july": 7,
    "august": 8,
    "september": 9,
    "october": 10,
    "november": 11,
    "december": 12,
}


def chunks(items: list[str], size: int):
    for i in range(0, len(items), size):
        yield items[i : i + size]


def retry_delay(headers, attempt: int) -> float:
    value = headers.get("Retry-After") if headers else None
    if value:
        if value.isdigit():
            return min(float(value), 30)
        try:
            dt = datetime.strptime(value, "%a, %d %b %Y %H:%M:%S %Z").replace(
                tzinfo=timezone.utc
            )
            return min(max((dt - datetime.now(timezone.utc)).total_seconds(), 1), 30)
        except ValueError:
            pass
    return min(2 ** (attempt + 1), 20)


def api_get(endpoint: str, params: dict) -> dict:
    params = {**params, "format": "json"}
    url = endpoint + "?" + urllib.parse.urlencode(params)
    cache_file = None
    if not NO_CACHE:
        cache_file = CACHE_DIR / (hashlib.sha256(url.encode()).hexdigest() + ".json")
        try:
            if (
                cache_file.exists()
                and time.time() - cache_file.stat().st_mtime < CACHE_TTL
            ):
                return json.loads(cache_file.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            pass
    last_error = None
    for attempt in range(5):
        req = urllib.request.Request(url, headers={"User-Agent": UA})
        try:
            with urllib.request.urlopen(req, timeout=25) as resp:
                raw = resp.read()
            if not raw.strip():
                raise json.JSONDecodeError("empty response", "", 0)
            data = json.loads(raw.decode("utf-8"))
            if "error" in data:
                code = data["error"].get("code")
                if code == "maxlag" and attempt < 4:
                    time.sleep(2 ** (attempt + 1))
                    continue
                raise RuntimeError(data["error"].get("info", "API error"))
            if cache_file:
                try:
                    CACHE_DIR.mkdir(parents=True, exist_ok=True)
                    cache_file.write_text(json.dumps(data), encoding="utf-8")
                except OSError:
                    pass
            time.sleep(1.0)
            return data
        except json.JSONDecodeError as e:
            last_error = e
            if attempt < 4:
                time.sleep(2 ** (attempt + 1))
                continue
            raise RuntimeError(f"invalid JSON response from {endpoint}: {e}") from e
        except urllib.error.HTTPError as e:
            last_error = e
            if e.code in (429, 500, 502, 503, 504) and attempt < 4:
                time.sleep(retry_delay(e.headers, attempt))
                continue
            raise RuntimeError(f"HTTP {e.code} from {endpoint}") from e
        except (urllib.error.URLError, TimeoutError) as e:
            last_error = e
            if attempt < 4:
                time.sleep(2 ** (attempt + 1))
                continue
            raise RuntimeError(f"network error: {e}") from e
    raise RuntimeError(str(last_error))


def resolve_title(name: str, redirects: dict[str, str]) -> str:
    title = name
    seen = set()
    while title in redirects and title not in seen:
        seen.add(title)
        title = redirects[title]
    return title


def fetch_wikipedia(names: list[str]) -> dict[str, dict]:
    result: dict[str, dict] = {}
    for chunk in chunks(names, 20):
        data = api_get(
            WIKIPEDIA_API,
            {
                "action": "query",
                "titles": "|".join(chunk),
                "redirects": "1",
                "prop": "pageprops|revisions",
                "rvprop": "content",
                "rvslots": "main",
                "maxlag": "5",
            },
        )
        query = data.get("query", {})
        redirects = {}
        for item in query.get("normalized", []):
            redirects[item["from"]] = item["to"]
        for item in query.get("redirects", []):
            redirects[item["from"]] = item["to"]
        pages = {
            page.get("title", ""): page for page in query.get("pages", {}).values()
        }
        for name in chunk:
            title = resolve_title(name, redirects)
            page = pages.get(title)
            if not page or "missing" in page:
                result[name] = {"error": f"Wikipedia page not found: {name}"}
                continue
            wikitext = ""
            revisions = page.get("revisions") or []
            if revisions:
                wikitext = revisions[0].get("slots", {}).get("main", {}).get("*", "")
            result[name] = {
                "title": page.get("title", title),
                "qid": (page.get("pageprops") or {}).get("wikibase_item"),
                "wikitext": wikitext,
            }
    return result


def fetch_entities(qids: list[str]) -> dict[str, dict]:
    result: dict[str, dict] = {}
    for chunk in chunks(sorted(set(qids)), 40):
        data = api_get(
            WIKIDATA_API,
            {
                "action": "wbgetentities",
                "ids": "|".join(chunk),
                "props": "labels|descriptions|claims",
                "languages": "en|ru",
            },
        )
        result.update(data.get("entities", {}))
    return result


def fetch_labels(qids: list[str]) -> dict[str, dict]:
    result: dict[str, dict] = {}
    for chunk in chunks(sorted(set(qids)), 40):
        data = api_get(
            WIKIDATA_API,
            {
                "action": "wbgetentities",
                "ids": "|".join(chunk),
                "props": "labels",
                "languages": "en|ru",
            },
        )
        for qid, entity in data.get("entities", {}).items():
            labels = entity.get("labels", {})
            result[qid] = {
                "ru": labels.get("ru", {}).get("value"),
                "en": labels.get("en", {}).get("value"),
            }
    return result


def claim_values(entity: dict, prop: str) -> list:
    claims = entity.get("claims", {}).get(prop, [])
    rank_order = {"preferred": 0, "normal": 1}
    claims = sorted(claims, key=lambda c: rank_order.get(c.get("rank", "normal"), 2))
    values = []
    for claim in claims:
        snak = claim.get("mainsnak", {})
        if snak.get("snaktype") != "value":
            continue
        value = snak.get("datavalue", {}).get("value")
        if value is not None:
            values.append(value)
        if claim.get("rank") == "preferred":
            break
    return values


def item_ids(entity: dict, prop: str) -> list[str]:
    result = []
    for value in claim_values(entity, prop):
        if isinstance(value, dict) and value.get("id") and value["id"] not in result:
            result.append(value["id"])
    return result


def parse_wd_date(value: dict) -> tuple[date, str] | None:
    try:
        match = re.match(r"^[+-]?(\d{4,})-(\d{2})-(\d{2})", value["time"])
        if not match:
            return None
        year, month, day = map(int, match.groups())
        if year <= 0:
            return None
        precision = value.get("precision", 11)
        if precision >= 11:
            return date(year, month, day), "day"
        if precision == 10:
            return date(year, month, 1), "month"
        if precision == 9:
            return date(year, 1, 1), "year"
    except (KeyError, ValueError):
        return None
    return None


def format_ru_date(dt: date, precision: str) -> str:
    if precision == "day":
        return f"{dt.day} {MONTHS_RU_GEN[dt.month - 1]} {dt.year}"
    if precision == "month":
        return f"{MONTHS_RU[dt.month - 1]} {dt.year}"
    return str(dt.year)


def format_iso_date(dt: date, precision: str) -> str:
    if precision == "day":
        return dt.isoformat()
    if precision == "month":
        return f"{dt.year:04d}-{dt.month:02d}"
    return str(dt.year)


def parse_wikipedia_date(line: str) -> date | None:
    if not line:
        return None
    match = re.search(r"\|\s*(\d{4})\s*\|\s*(\d{1,2})\s*\|\s*(\d{1,2})", line)
    if match:
        year, month, day = map(int, match.groups())
        try:
            return date(year, month, day)
        except ValueError:
            pass
    month_names = "|".join(MONTHS_EN)
    match = re.search(rf"(\d{{1,2}})\s+({month_names})\s+(\d{{4}})", line, re.I)
    if match:
        day, month, year = (
            int(match.group(1)),
            MONTHS_EN[match.group(2).lower()],
            int(match.group(3)),
        )
        try:
            return date(year, month, day)
        except ValueError:
            pass
    match = re.search(rf"({month_names})\s+(\d{{1,2}}),?\s+(\d{{4}})", line, re.I)
    if match:
        month, day, year = (
            MONTHS_EN[match.group(1).lower()],
            int(match.group(2)),
            int(match.group(3)),
        )
        try:
            return date(year, month, day)
        except ValueError:
            pass
    return None


def infobox_field(wikitext: str, field: str) -> str:
    lines = wikitext.splitlines()
    pattern = re.compile(r"^\s*\|\s*" + re.escape(field) + r"\s*=\s*(.*)$")
    for i, line in enumerate(lines):
        match = pattern.match(line)
        if not match:
            continue
        parts = [match.group(1)]
        for nxt in lines[i + 1 : i + 8]:
            if re.match(r"^\s*(\||\}\})", nxt):
                break
            parts.append(nxt)
        return " ".join(parts).strip()
    return ""


def clean_wiki(text: str) -> str:
    text = re.sub(r"<ref[^>]*/>", "", text)
    text = re.sub(r"<ref[^>]*>.*?</ref>", "", text, flags=re.S | re.I)
    text = re.sub(r"<!--.*?-->", "", text, flags=re.S)
    text = re.sub(r"<br\s*/?>", ", ", text, flags=re.I)
    for _ in range(3):

        def replace_list(match: re.Match) -> str:
            parts = [p.strip() for p in match.group(1).split("|")]
            name = parts[0].strip().lower()
            if name in (
                "hlist",
                "flatlist",
                "ubl",
                "unbulleted list",
                "plainlist",
                "plain list",
            ):
                args = [clean_wiki(p) for p in parts[1:] if "=" not in p and p.strip()]
                return ", ".join(a for a in args if a)
            if name in ("nowrap", "nobr", "small", "big", "plain text"):
                args = [p for p in parts[1:] if "=" not in p]
                return clean_wiki("|".join(args))
            if name in ("lang", "lang-en", "lang-ru"):
                args = [p for p in parts[1:] if "=" not in p]
                return clean_wiki(args[-1]) if args else ""
            if name in ("flag", "flagcountry", "flagicon"):
                args = [p for p in parts[1:] if "=" not in p]
                return clean_wiki(args[-1]) if args else ""
            return ""

        text = re.sub(r"\{\{([^{}]*)\}\}", replace_list, text)
    text = re.sub(r"\[\[([^\]|]+)\|([^\]]+)\]\]", r"\2", text)
    text = re.sub(r"\[\[([^\]]+)\]\]", r"\1", text)
    text = text.replace("'''", "").replace("''", "")
    text = re.sub(r"\s+", " ", text)
    text = re.sub(r"\s+,", ",", text)
    return text.strip(" ,")


def label_pair(qid: str, labels: dict[str, dict]) -> dict:
    pair = labels.get(qid, {})
    return {"qid": qid, "ru": pair.get("ru"), "en": pair.get("en")}


def display_label(pair: dict) -> str:
    ru, en = pair.get("ru"), pair.get("en")
    if ru and en and ru != en:
        return f"{ru} / {en}"
    if ru:
        return ru
    if en:
        return f"{en} (no ru label)"
    return pair["qid"]


def build_facts(
    name: str, wiki_info: dict, entity: dict, labels: dict[str, dict]
) -> dict:
    qid = wiki_info["qid"]
    descriptions = entity.get("descriptions", {})
    desc_ru = descriptions.get("ru", {}).get("value")
    desc_en = descriptions.get("en", {}).get("value")
    birth_dates = [parse_wd_date(v) for v in claim_values(entity, "P569")]
    birth_dates = [v for v in birth_dates if v]
    born = None
    if birth_dates:
        dt, precision = birth_dates[0]
        born = {
            "date": dt,
            "precision": precision,
            "ru": format_ru_date(dt, precision),
            "iso": format_iso_date(dt, precision),
        }
    death_dates = [parse_wd_date(v) for v in claim_values(entity, "P570")]
    death_dates = [v for v in death_dates if v]
    died = None
    if death_dates:
        dt, precision = death_dates[0]
        died = {
            "date": dt,
            "precision": precision,
            "ru": format_ru_date(dt, precision),
            "iso": format_iso_date(dt, precision),
        }
    wikitext = wiki_info.get("wikitext", "")
    wiki_birth_date = parse_wikipedia_date(infobox_field(wikitext, "birth_date"))
    wiki_birth_place = clean_wiki(infobox_field(wikitext, "birth_place"))
    years_raw = clean_wiki(infobox_field(wikitext, "years_active"))
    years_match = re.search(r"\b(1[89]\d{2}|20\d{2})\b", years_raw)
    years_start = int(years_match.group(1)) if years_match else None
    websites = [v for v in claim_values(entity, "P856") if isinstance(v, str)]
    imdb = next((v for v in claim_values(entity, "P345") if isinstance(v, str)), None)
    return {
        "name": name,
        "qid": qid,
        "wikipedia_title": wiki_info.get("title", name),
        "wikipedia_url": "https://en.wikipedia.org/wiki/"
        + wiki_info.get("title", name).replace(" ", "_"),
        "wikidata_url": f"https://www.wikidata.org/wiki/{qid}",
        "description_ru": desc_ru,
        "description_en": desc_en,
        "born": born,
        "died": died,
        "wikipedia_born": wiki_birth_date.isoformat() if wiki_birth_date else None,
        "wikipedia_birth_place": wiki_birth_place,
        "birthplace": [label_pair(q, labels) for q in item_ids(entity, "P19")],
        "citizenship": [label_pair(q, labels) for q in item_ids(entity, "P27")],
        "occupations": [label_pair(q, labels) for q in item_ids(entity, "P106")],
        "years_active": years_raw or None,
        "years_active_start": years_start,
        "official_websites": websites,
        "imdb": imdb,
    }


def fetch_facts(names: list[str]) -> dict[str, dict]:
    wiki = fetch_wikipedia(names)
    qids = [info.get("qid") for info in wiki.values() if info.get("qid")]
    entities = fetch_entities([q for q in qids if q])
    related = []
    for qid in qids:
        entity = entities.get(qid)
        if not entity:
            continue
        for prop in ("P19", "P27", "P106"):
            related.extend(item_ids(entity, prop))
    labels = fetch_labels(related) if related else {}
    result = {}
    for name in names:
        info = wiki.get(name, {})
        if info.get("error"):
            result[name] = {"error": info["error"]}
            continue
        qid = info.get("qid")
        if not qid:
            result[name] = {
                "error": f"no Wikidata item linked to Wikipedia page: {info.get('title', name)}"
            }
            continue
        entity = entities.get(qid)
        if not entity or "missing" in entity:
            result[name] = {"error": f"Wikidata entity not found: {qid}"}
            continue
        result[name] = build_facts(name, info, entity, labels)
    return result


def print_facts(facts: dict) -> None:
    print(f"Name: {facts['name']} ({facts['qid']})")
    print(f"Wikipedia: {facts['wikipedia_url']}")
    print(f"Wikidata: {facts['wikidata_url']}")
    if facts.get("description_ru"):
        print(f"Description: {facts['description_ru']}")
    elif facts.get("description_en"):
        print(f"Description: {facts['description_en']} (en)")
    if facts.get("born"):
        b = facts["born"]
        print(f"Born: {b['ru']} ({b['iso']}; Wikidata)")
    if facts.get("died"):
        d = facts["died"]
        print(f"Died: {d['ru']} ({d['iso']}; Wikidata)")
    if facts.get("birthplace"):
        print("Birthplace: " + "; ".join(display_label(p) for p in facts["birthplace"]))
    if facts.get("citizenship"):
        print(
            "Citizenship: " + "; ".join(display_label(p) for p in facts["citizenship"])
        )
    if facts.get("occupations"):
        print(
            "Occupations: " + "; ".join(display_label(p) for p in facts["occupations"])
        )
    if facts.get("years_active"):
        print(f"Years active: {facts['years_active']} (enwiki infobox)")
    if facts.get("wikipedia_birth_place"):
        print(f"Wikipedia birth_place: {facts['wikipedia_birth_place']}")
    if facts.get("wikipedia_born"):
        print(f"Wikipedia birth_date: {facts['wikipedia_born']}")
        wd = facts.get("born")
        if wd and wd["iso"] != facts["wikipedia_born"]:
            print(
                f"WARNING: Wikidata says {wd['iso']}, Wikipedia says {facts['wikipedia_born']}"
            )
    if facts.get("official_websites"):
        print("Official website: " + " ".join(facts["official_websites"]))
    if facts.get("imdb"):
        print(f"IMDb: https://www.imdb.com/name/{facts['imdb']}/")


def parse_note_date(text: str):
    match = re.search(
        r"(\d{1,2})\s+(января|февраля|марта|апреля|мая|июня|июля|августа|сентября|октября|ноября|декабря)\s+(\d{4})",
        text,
        re.I,
    )
    if match:
        day = int(match.group(1))
        month = MONTHS_RU_GEN.index(match.group(2).lower()) + 1
        year = int(match.group(3))
        try:
            return date(year, month, day), "day"
        except ValueError:
            pass
    month_names = "|".join(MONTHS_EN)
    match = re.search(rf"(\d{{1,2}})\s+({month_names})\s+(\d{{4}})", text, re.I)
    if match:
        day, month, year = (
            int(match.group(1)),
            MONTHS_EN[match.group(2).lower()],
            int(match.group(3)),
        )
        try:
            return date(year, month, day), "day"
        except ValueError:
            pass
    match = re.search(rf"({month_names})\s+(\d{{1,2}}),?\s+(\d{{4}})", text, re.I)
    if match:
        month, day, year = (
            MONTHS_EN[match.group(1).lower()],
            int(match.group(2)),
            int(match.group(3)),
        )
        try:
            return date(year, month, day), "day"
        except ValueError:
            pass
    match = re.search(r"\b(\d{4})-(\d{2})-(\d{2})\b", text)
    if match:
        try:
            return date(*map(int, match.groups())), "day"
        except ValueError:
            pass
    match = re.search(r"\b(1[89]\d{2}|20\d{2})\b", text)
    if match:
        return int(match.group(1)), "year"
    return None


def clean_heading(raw: str) -> str:
    text = raw.strip()
    text = re.sub(r"^\d+[.)]\s*", "", text)
    text = re.sub(r"\[\[([^\]|]+)\|([^\]]+)\]\]", r"\2", text)
    text = re.sub(r"\[\[([^\]]+)\]\]", r"\1", text)
    return text.replace("**", "").replace("*", "").strip()


def check_note(path: Path) -> int:
    text = path.read_text(encoding="utf-8")
    heading_re = re.compile(r"^#{2,5}\s+(.+?)\s*$")
    born_re = re.compile(r"\*\*Born:\*\*\s*(.*)")
    years_re = re.compile(r"\*\*Years active:\*\*\s*(.*)")
    profiles = []
    years_lines = []
    current = None
    for lineno, line in enumerate(text.splitlines(), 1):
        heading = heading_re.match(line)
        if heading:
            current = clean_heading(heading.group(1))
            continue
        born = born_re.search(line)
        if born and current:
            profiles.append(
                {"name": current, "value": born.group(1).strip(), "line": lineno}
            )
        years = years_re.search(line)
        if years and current:
            years_lines.append(
                {"name": current, "value": years.group(1).strip(), "line": lineno}
            )
    if not profiles:
        print(f"No **Born:** lines found in {path}", file=sys.stderr)
        return 2
    names = list(dict.fromkeys(p["name"] for p in profiles))
    facts = fetch_facts(names)
    failed = False
    for profile in profiles:
        name = profile["name"]
        info = facts.get(name, {})
        if info.get("error"):
            print(f"ERROR {name} (line {profile['line']}): {info['error']}")
            failed = True
            continue
        parsed = parse_note_date(profile["value"])
        if not parsed:
            print(
                f"ERROR {name} (line {profile['line']}): no date found in {profile['value']!r}"
            )
            failed = True
            continue
        note_value, precision = parsed
        born = info.get("born")
        if not born:
            print(f"ERROR {name}: Wikidata has no date of birth")
            failed = True
            continue
        wd_date = born["date"]
        wiki_born = (
            date.fromisoformat(info["wikipedia_born"])
            if info.get("wikipedia_born")
            else None
        )
        if precision == "year":
            ok = note_value == wd_date.year
            note_text = str(note_value)
            expected = str(wd_date.year)
        else:
            ok = note_value == wd_date
            note_text = format_ru_date(note_value, "day")
            expected = born["ru"]
        if ok:
            extra = ""
            if wiki_born and wiki_born != wd_date:
                extra = f" WARNING Wikipedia says {wiki_born.isoformat()}"
                print(
                    f"WARNING {name}: Wikidata {wd_date.isoformat()} != Wikipedia {wiki_born.isoformat()}"
                )
            print(f"OK {name}: born {expected}{extra}")
        else:
            wiki_text = (
                f", Wikipedia says {format_ru_date(wiki_born, 'day')}"
                if wiki_born
                else ""
            )
            print(
                f"MISMATCH {name} (line {profile['line']}): note says {note_text}, Wikidata says {expected}{wiki_text}"
            )
            failed = True
    for item in years_lines:
        name = item["name"]
        info = facts.get(name, {})
        if info.get("error") or not info.get("years_active_start"):
            continue
        match = re.search(r"\b(1[89]\d{2}|20\d{2})\b", item["value"])
        if not match:
            continue
        note_year = int(match.group(1))
        expected_year = info["years_active_start"]
        if note_year == expected_year:
            print(
                f"OK {name}: years active {note_year} (enwiki: {info['years_active']})"
            )
        else:
            print(
                f"MISMATCH {name} (line {item['line']}): note says years active from {note_year}, "
                f"enwiki infobox says {info['years_active']}"
            )
            failed = True
    return 1 if failed else 0


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Fetch or check biographical facts from Wikidata and Wikipedia."
    )
    parser.add_argument(
        "name", nargs="?", help="person name, exact English Wikipedia title"
    )
    parser.add_argument("--json", action="store_true", help="print JSON")
    parser.add_argument(
        "--check",
        type=Path,
        metavar="NOTE",
        help="check Born and Years active lines in a note",
    )
    parser.add_argument(
        "--no-cache", action="store_true", help="ignore the local API cache"
    )
    args = parser.parse_args()
    global NO_CACHE
    NO_CACHE = args.no_cache
    try:
        if args.check:
            return check_note(args.check)
        if not args.name:
            parser.error("name is required unless --check is used")
        facts = fetch_facts([args.name])
        info = facts[args.name]
        if info.get("error"):
            print(f"ERROR: {info['error']}", file=sys.stderr)
            return 1
        if args.json:
            print(json.dumps(info, ensure_ascii=False, indent=2, default=str))
        else:
            print_facts(info)
        return 0
    except RuntimeError as e:
        print(f"ERROR: {e}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
