#!/usr/bin/env python3
"""Materialize the newest image attached in this OpenCode session to a local file.

A photo pasted or attached in chat reaches the model as media, with no disk
path. With experimental.session_asset on, the server indexes session media
and serves it back; this script lists image assets for the current session
($OPENCODE_SESSION_ID, or --session) through the local `opencode api` CLI
and saves the newest one to /tmp/opencode/reverse-image/ (or --out).

Stdlib only. The only subprocess is the local `opencode api` CLI; the only
files touched are the output image. Prints one JSON line/object on success:
{"path": ..., "source": "asset-path"|"blob", "mime": ..., "bytes": N, "name": ...}
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
from pathlib import Path

MIME_EXT = {
    "image/png": ".png",
    "image/jpeg": ".jpg",
    "image/gif": ".gif",
    "image/webp": ".webp",
}
OUT_DIR = Path("/tmp/opencode/reverse-image")


def fail(msg: str, code: int = 2) -> None:
    print(f"error: {msg}", file=sys.stderr)
    raise SystemExit(code)


def api_get(path: str) -> dict:
    try:
        r = subprocess.run(
            ["opencode", "api", "get", path], capture_output=True, text=True, timeout=60
        )
    except (OSError, subprocess.TimeoutExpired) as e:
        fail(f"cannot run 'opencode api get {path}': {e}")
    if r.returncode != 0:
        detail = (r.stderr or r.stdout or "").strip()[:300]
        fail(
            f"'opencode api get {path}' failed: {detail or 'exit ' + str(r.returncode)}",
            3,
        )
    try:
        return json.loads(r.stdout)
    except json.JSONDecodeError:
        fail(f"'opencode api get {path}' did not return JSON", 3)


def download_blob(blob_id: str, out: Path) -> None:
    out.parent.mkdir(parents=True, exist_ok=True)
    try:
        with out.open("wb") as fh:
            r = subprocess.run(
                ["opencode", "api", "get", f"/api/experimental/blob/{blob_id}/content"],
                stdout=fh,
                stderr=subprocess.PIPE,
                timeout=120,
            )
    except (OSError, subprocess.TimeoutExpired) as e:
        fail(f"cannot download blob {blob_id}: {e}", 3)
    if r.returncode != 0:
        out.unlink(missing_ok=True)
        fail(
            f"blob download failed: {(r.stderr or b'').decode('utf-8', 'replace').strip()[:300]}",
            3,
        )


def looks_like_image(p: Path) -> bool:
    head = p.read_bytes()[:16]
    return (
        head.startswith(b"\x89PNG")
        or head.startswith(b"\xff\xd8\xff")
        or head.startswith((b"GIF87a", b"GIF89a"))
        or (head[:4] == b"RIFF" and head[8:12] == b"WEBP")
    )


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--session", help="session id (default: $OPENCODE_SESSION_ID)")
    ap.add_argument(
        "--out",
        help="output file path (default: /tmp/opencode/reverse-image/session-image-<time>.<ext>)",
    )
    ap.add_argument(
        "--list", action="store_true", help="list image assets only, do not download"
    )
    args = ap.parse_args()

    sid = args.session or os.environ.get("OPENCODE_SESSION_ID", "").strip()
    if not sid:
        fail(
            "no session id: pass --session or run inside an opencode session (OPENCODE_SESSION_ID)"
        )

    resp = api_get(
        f"/api/experimental/session/{sid}/asset?type=image&order=desc&limit=5"
    )
    items = resp.get("data") or []
    if args.list:
        print(json.dumps(items, indent=2))
        return 0
    if not items:
        fail(
            "no image assets in this session: nothing was attached, or session_asset is off / service not restarted yet"
        )

    asset = items[0]
    mime = asset.get("mime") or "image/png"
    ext = MIME_EXT.get(mime, ".png")
    result = {
        "source": "",
        "mime": mime,
        "bytes": asset.get("bytes"),
        "name": asset.get("name"),
    }

    asset_path = asset.get("path")
    if asset_path and Path(asset_path).is_file():
        result["path"] = asset_path
        result["source"] = "asset-path"
        print(json.dumps(result))
        return 0

    blob_id = asset.get("blobID")
    if not blob_id:
        fail(f"newest image asset has neither a disk path nor a blobID: {asset}")
    out = (
        Path(args.out).expanduser()
        if args.out
        else OUT_DIR / f"session-image-{time.strftime('%Y%m%d-%H%M%S')}{ext}"
    )
    download_blob(blob_id, out)
    if not out.is_file() or out.stat().st_size == 0 or not looks_like_image(out):
        out.unlink(missing_ok=True)
        fail(
            "downloaded blob is not a valid PNG/JPEG/GIF/WebP image (endpoint returned something else)"
        )
    result["path"] = str(out)
    result["source"] = "blob"
    result["bytes"] = out.stat().st_size
    print(json.dumps(result))
    return 0


if __name__ == "__main__":
    sys.exit(main())
