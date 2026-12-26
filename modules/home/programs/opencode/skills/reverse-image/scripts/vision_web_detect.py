#!/usr/bin/env python3
"""Google Cloud Vision WEB_DETECTION lookup for the reverse-image skill.

Auditable by design:
- Python standard library only, no third-party packages to install.
- The only network destination is vision.googleapis.com:443 (constants below).
- No subprocess, no eval/exec, no downloads, no file writes, no redirect following.
- The API key is read from GOOGLE_VISION_API_KEY or
  ~/.config/opencode/google-vision.key and is never printed or logged.

Usage:
  vision_web_detect.py IMAGE [--max-results 10] [--dry-run]
"""

from __future__ import annotations

import argparse
import base64
import html
import http.client
import json
import os
import re
import sys
from pathlib import Path

HOST = "vision.googleapis.com"
PATH = "/v1/images:annotate"
MAX_IMAGE_BYTES = 9_000_000  # stay under the Vision request limit after base64
KEY_FILE = Path.home() / ".config" / "opencode" / "google-vision.key"
ALLOWED_SUFFIXES = {".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp", ".tif", ".tiff"}


def fail(msg: str, code: int = 2) -> None:
    print(f"error: {msg}", file=sys.stderr)
    raise SystemExit(code)


def read_key() -> str:
    env = os.environ.get("GOOGLE_VISION_API_KEY", "").strip()
    if env:
        return env
    try:
        text = KEY_FILE.read_text(encoding="utf-8")
    except FileNotFoundError:
        fail(
            f"no API key: set GOOGLE_VISION_API_KEY or create {KEY_FILE} "
            "with the key alone on one line (see SKILL.md, Key setup)"
        )
    except OSError as e:
        fail(f"cannot read key file {KEY_FILE}: {e.strerror or e}")
    for line in text.splitlines():
        key = line.strip().strip('"').strip("'")
        if key:
            return key
    fail(f"key file {KEY_FILE} has no key in it")


def check_key_shape(key: str) -> None:
    if any(c.isspace() for c in key):
        fail(
            "API key contains whitespace: put exactly one key, on one line, no quotes or spaces"
        )
    if not key.startswith("AIza"):
        print(
            "warning: key does not start with AIza; check you copied the full key",
            file=sys.stderr,
        )


def load_image(path: str) -> tuple[Path, bytes]:
    p = Path(path).expanduser()
    if not p.is_file():
        fail(f"image not found: {p}")
    if p.suffix.lower() not in ALLOWED_SUFFIXES:
        fail(
            f"unsupported image type '{p.suffix}': use jpg, png, gif, webp, bmp or tiff"
        )
    data = p.read_bytes()
    if not data:
        fail("image file is empty")
    if len(data) > MAX_IMAGE_BYTES:
        fail(
            f"image is {len(data)} bytes, over the {MAX_IMAGE_BYTES} limit: "
            "crop or resize it first (magick img -resize 1600x1600 img)"
        )
    return p, data


def build_payload(data: bytes, max_results: int) -> dict:
    return {
        "requests": [
            {
                "image": {"content": base64.b64encode(data).decode("ascii")},
                "features": [{"type": "WEB_DETECTION", "maxResults": max_results}],
            }
        ]
    }


def clean_text(s: object, limit: int = 200) -> str:
    # page titles come back with <b> markup; keep them as plain evidence text
    s = html.unescape(re.sub(r"<[^>]+>", " ", str(s or "")))
    return " ".join(s.split())[:limit]


def summarize(resp: dict, image_name: str, cap: int) -> dict:
    try:
        wd = resp["responses"][0].get("webDetection", {})
    except (KeyError, IndexError, TypeError, AttributeError):
        fail("unexpected API response shape (no responses[0].webDetection)", 3)

    def urls(items: object) -> list:
        return [
            i.get("url", "")
            for i in (items or [])[:cap]
            if isinstance(i, dict) and i.get("url")
        ]

    pages = []
    for pg in (wd.get("pagesWithMatchingImages") or [])[:cap]:
        if not isinstance(pg, dict):
            continue
        pages.append(
            {
                "url": pg.get("url", ""),
                "title": clean_text(pg.get("pageTitle", "")),
                "matchingImages": len(pg.get("partialMatchingImages") or []),
            }
        )
    return {
        "image": image_name,
        "bestGuessLabels": [
            {"label": e.get("label", ""), "language": e.get("languageCode", "")}
            for e in (wd.get("bestGuessLabels") or [])[:cap]
            if isinstance(e, dict)
        ],
        "webEntities": [
            {"description": e.get("description", ""), "score": e.get("score")}
            for e in (wd.get("webEntities") or [])[:cap]
            if isinstance(e, dict)
        ],
        "fullMatchingImages": urls(wd.get("fullMatchingImages")),
        "partialMatchingImages": urls(wd.get("partialMatchingImages")),
        "pagesWithMatchingImages": pages,
        "visuallySimilarImages": urls(wd.get("visuallySimilarImages")),
    }


def call_api(key: str, payload: dict) -> dict:
    body = json.dumps(payload).encode("utf-8")
    conn = http.client.HTTPSConnection(HOST, 443, timeout=60)
    try:
        # the key travels only in this request line to Google; it is never printed
        conn.request(
            "POST",
            PATH + "?key=" + key,
            body=body,
            headers={"Content-Type": "application/json; charset=utf-8"},
        )
        r = conn.getresponse()
        raw = r.read()
    except (OSError, http.client.HTTPException) as e:
        fail(f"request to {HOST} failed: {e}", 3)
    finally:
        conn.close()
    try:
        data = json.loads(raw.decode("utf-8", "replace"))
    except json.JSONDecodeError:
        fail(f"API returned HTTP {r.status} with a non-JSON body", 3)
    if r.status != 200:
        msg = str((data.get("error") or {}).get("message") or "")[:300]
        fail(f"API returned HTTP {r.status}: {msg or 'no error message'}", 3)
    return data


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument(
        "image", nargs="?", help="path to a jpg/png/gif/webp/bmp/tiff image"
    )
    ap.add_argument("--image", dest="image_opt", help="same as the positional argument")
    ap.add_argument(
        "--max-results",
        type=int,
        default=10,
        help="results per list, 1-50 (default 10)",
    )
    ap.add_argument(
        "--dry-run",
        action="store_true",
        help="print request shape only; no network, key not read",
    )
    args = ap.parse_args()

    image = args.image_opt or args.image
    if not image:
        ap.error("an image path is required")
    if not 1 <= args.max_results <= 50:
        fail("--max-results must be between 1 and 50")

    p, data = load_image(image)

    if args.dry_run:
        if os.environ.get("GOOGLE_VISION_API_KEY", "").strip():
            source = "env GOOGLE_VISION_API_KEY"
        elif KEY_FILE.is_file():
            source = f"file {KEY_FILE}"
        else:
            source = "none (no key found)"
        print(
            json.dumps(
                {
                    "dryRun": True,
                    "endpoint": f"POST https://{HOST}{PATH}",
                    "feature": "WEB_DETECTION",
                    "image": p.name,
                    "imageBytes": len(data),
                    "base64Chars": len(base64.b64encode(data)),
                    "maxResults": args.max_results,
                    "keySource": source,
                },
                indent=2,
            )
        )
        return 0

    key = read_key()
    check_key_shape(key)
    resp = call_api(key, build_payload(data, args.max_results))
    print(
        json.dumps(
            summarize(resp, p.name, args.max_results), ensure_ascii=False, indent=2
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
