#!/usr/bin/env python3
"""Check that quotes and numbers in a claim table exist in saved sources.

Usage:
    python3 verify_claims.py claims.json [--strict-numbers] [--json]

claims.json:
{
  "sources": {"1": "source-1.txt", "2": "source-2.txt"},
  "claims": [
    {"claim": "...", "quote": "...", "source": "1"}
  ]
}

Source paths are relative to the JSON file. Exit code 1 if a quote is not
found, or if --strict-numbers is set and a number is missing.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import unicodedata
from pathlib import Path

DASHES = {"\u2014": "-", "\u2013": "-", "\u2212": "-"}
QUOTES = {
    "\u00ab": '"', "\u00bb": '"', "\u201c": '"', "\u201d": '"',
    "\u2018": "'", "\u2019": "'",
}


def norm(text: str) -> str:
    text = unicodedata.normalize("NFKC", text)
    for src, dst in {**DASHES, **QUOTES}.items():
        text = text.replace(src, dst)
    text = re.sub(r"\s+", " ", text)
    return text.strip().casefold()


def quote_parts(quote: str) -> list[str]:
    quote = re.sub(r"\[[^\]]*\]", " ", quote)
    return [part.strip() for part in re.split(r"\.\.\.|\u2026", quote) if part.strip()]


def find_quote(quote: str, source: str) -> tuple[bool, str]:
    haystack = norm(source)
    parts = quote_parts(quote)
    if not parts:
        return False, "empty quote"
    for part in parts:
        if norm(part) not in haystack:
            return False, f"not found: {part[:100]!r}"
    return True, "ok"


def numbers(text: str) -> list[str]:
    return re.findall(r"\d[\d.,]*\s*%?", text)


def find_numbers(claim: str, source: str) -> list[str]:
    haystack = norm(source).replace(" ", "")
    missing = []
    for number in numbers(claim):
        n = norm(number).replace(" ", "")
        variants = {n, n.replace(",", "").replace(".", "")}
        if not any(variant in haystack for variant in variants):
            missing.append(number)
    return missing


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify a claim table against saved sources.")
    parser.add_argument("claims", type=Path, help="JSON claim table")
    parser.add_argument("--strict-numbers", action="store_true", help="fail when a number is missing")
    parser.add_argument("--json", action="store_true", help="print JSON")
    args = parser.parse_args()

    data = json.loads(args.claims.read_text(encoding="utf-8"))
    base = args.claims.parent
    sources = {}
    for key, value in data.get("sources", {}).items():
        sources[str(key)] = (base / value).read_text(encoding="utf-8")

    results = []
    failed = False
    for index, claim in enumerate(data.get("claims", []), start=1):
        source_id = str(claim.get("source", ""))
        source = sources.get(source_id)
        quote = claim.get("quote", "")
        claim_text = claim.get("claim", "")
        if source is None:
            quote_ok, quote_detail = False, f"unknown source {source_id!r}"
            missing = numbers(claim_text)
        else:
            quote_ok, quote_detail = find_quote(quote, source)
            missing = find_numbers(claim_text, source)
        numbers_ok = not missing
        if not quote_ok or (args.strict_numbers and not numbers_ok):
            failed = True
        results.append({
            "index": index,
            "claim": claim_text,
            "source": source_id,
            "quote_ok": quote_ok,
            "quote_detail": quote_detail,
            "numbers_ok": numbers_ok,
            "missing_numbers": missing,
        })

    if args.json:
        print(json.dumps({"ok": not failed, "results": results}, ensure_ascii=False, indent=2))
    else:
        for result in results:
            status = "OK" if result["quote_ok"] and result["numbers_ok"] else "FAIL"
            print(f"{result['index']}. {status}: {result['claim'][:100]!r}")
            if not result["quote_ok"]:
                print(f"   quote: {result['quote_detail']}")
            if result["missing_numbers"]:
                print(f"   numbers not found: {', '.join(result['missing_numbers'])}")
        verified = sum(1 for r in results if r["quote_ok"] and r["numbers_ok"])
        print(f"\n{verified}/{len(results)} fully verified")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
