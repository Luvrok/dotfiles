#!/usr/bin/env python3
"""Add a manually found torrent to qBittorrent and import it into Radarr.

Workflow this replaces: hand-rolled curl + sqlite checks after a magnet was
added directly to qBittorrent (not grabbed by Radarr), so Radarr never saw
the download in its queue and the Manual Import UI stayed empty.

Subcommands:
    lookup TITLE            Radarr/TMDb lookup: release/digital dates, status
    add MAGNET_OR_HASH      qBittorrent add with category + downloadDir
    status HASH             qBittorrent progress for one torrent
    wait HASH               poll until 100% (uploading), then stop
    import HASH [--movie-id N]
                            ManualImport via POST /api/v3/command, then verify
    check MOVIE_ID         movie hasFile / movieFileId
    probe PATH             ffprobe summary: codec, resolution, color, audio

Environment:
    RADARR_API_KEY          required for Radarr calls. Never hardcode it:
                            read it from Settings > General (input name=apiKey)
                            in the Radarr UI and pass it via the environment.
    RADARR_URL              default http://127.0.0.1:7878
    QB_URL                  default http://127.0.0.1:8140 (localhost, no auth)
    QB_CATEGORY             default radarr (Radarr's qBittorrent client uses it)
    QB_DOWNLOAD_DIR         default /media/outer-1/downloads/radarr
    IMPORT_POLL_SECONDS     default 30
    IMPORT_TIMEOUT_SECONDS   default 3600

No third-party dependencies.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

RADARR_URL = os.environ.get("RADARR_URL", "http://127.0.0.1:7878").rstrip("/")
QB_URL = os.environ.get("QB_URL", "http://127.0.0.1:8140").rstrip("/")
QB_CATEGORY = os.environ.get("QB_CATEGORY", "radarr")
QB_DOWNLOAD_DIR = os.environ.get("QB_DOWNLOAD_DIR", "/media/outer-1/downloads/radarr")
POLL_SECONDS = int(os.environ.get("IMPORT_POLL_SECONDS", "30"))
TIMEOUT_SECONDS = int(os.environ.get("IMPORT_TIMEOUT_SECONDS", "3600"))


def die(msg: str) -> None:
    print(f"error: {msg}", file=sys.stderr)
    sys.exit(1)


def http(method: str, url: str, data: dict | None = None, headers: dict | None = None) -> dict:
    body = None
    hdrs = dict(headers or {})
    if data is not None:
        if isinstance(data, dict) and "form" in data:
            body = urllib.parse.urlencode(data["form"]).encode()
            hdrs["Content-Type"] = "application/x-www-form-urlencoded"
        else:
            body = json.dumps(data).encode()
            hdrs["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=body, headers=hdrs, method=method)
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            raw = resp.read().decode()
    except urllib.error.HTTPError as e:
        die(f"{method} {url} -> HTTP {e.code}: {e.read().decode()[:400]}")
    except (urllib.error.URLError, TimeoutError) as e:
        die(f"{method} {url} failed: {e}")
    try:
        return json.loads(raw)
    except json.JSONDecodeError:
        return {"raw": raw}


def api_key() -> str:
    key = os.environ.get("RADARR_API_KEY", "")
    if not key:
        die("RADARR_API_KEY is not set. Read it from Settings > General "
            "(input name=apiKey) in the Radarr UI and pass it via the environment.")
    return key


def radarr(method: str, path: str, data: dict | None = None) -> dict:
    return http(method, f"{RADARR_URL}{path}", data, {"X-Api-Key": api_key()})


def qb(method: str, path: str, form: dict | None = None) -> dict:
    return http(method, f"{QB_URL}{path}", {"form": form} if form else None)


def normalize_hash(arg: str) -> str:
    if arg.lower().startswith("magnet:"):
        q = urllib.parse.parse_qs(urllib.parse.urlparse(arg).query)
        xt = q.get("xt", [""])[0]
        if not xt.lower().startswith("urn:btih:"):
            die(f"magnet has no btih: {arg}")
        return xt.split(":", 2)[2].lower()
    if len(arg) != 40 or not all(c in "0123456789abcdefABCDEF" for c in arg):
        die(f"not a 40-char hex hash or magnet: {arg}")
    return arg.lower()


def find_torrent(h: str) -> dict | None:
    for t in qb("GET", "/api/v2/torrents/info"):
        if t["hash"].lower() == h:
            return t
    return None


def cmd_lookup(args: argparse.Namespace) -> None:
    results = radarr("GET", f"/api/v3/movie/lookup?term={urllib.parse.quote(args.title)}")
    if not isinstance(results, list):
        die(f"lookup failed: {results}")
    for x in results[:6]:
        print(f"{x.get('title')} ({x.get('year')}) tmdb={x.get('tmdbId')} "
              f"release={x.get('releaseDate')} digital={x.get('digitalRelease')} "
              f"status={x.get('status')} runtime={x.get('runtime')} genres={x.get('genres')}")


def cmd_add(args: argparse.Namespace) -> None:
    # qBittorrent accepts 'urls', not 'magnetUri' (magnetUri gave Conflict).
    # Category and downloadDir must be set at add time: setDownloadFolder
    # does not exist in this build, and setCategory wants 'hashes', not 'hash'.
    magnet = args.magnet
    if not magnet.lower().startswith("magnet:"):
        magnet = f"magnet:?xt=urn:btih:{args.magnet.upper()}"
    result = qb("POST", "/api/v2/torrents/add", {
        "urls": magnet,
        "category": QB_CATEGORY,
        "savepath": QB_DOWNLOAD_DIR,
        "downloadDir": QB_DOWNLOAD_DIR,
    })
    print(json.dumps(result))
    if result.get("success_count", 0) == 0:
        die("torrent was not added")


def cmd_status(args: argparse.Namespace) -> None:
    t = find_torrent(normalize_hash(args.hash))
    if not t:
        die("torrent not found in qBittorrent")
    print(f"{t['state']} {t['progress'] * 100:.2f}% cat={t['category']!r} "
          f"seeds={t['num_seeds']} dlspeed={t['dlspeed'] / 1e6:.2f} MB/s -> {t['content_path']}")


def cmd_wait(args: argparse.Namespace) -> None:
    h = normalize_hash(args.hash)
    deadline = time.time() + args.timeout
    while time.time() < deadline:
        t = find_torrent(h)
        if t and t["progress"] >= 1.0:
            print(f"done: {t['state']} 100% -> {t['content_path']}")
            return
        if t:
            print(f"waiting: {t['state']} {t['progress'] * 100:.1f}% "
                  f"seeds={t['num_seeds']} dlspeed={t['dlspeed'] / 1e6:.2f} MB/s")
        time.sleep(POLL_SECONDS)
    die("timeout waiting for the download")


def cmd_import(args: argparse.Namespace) -> None:
    h = normalize_hash(args.hash)
    t = find_torrent(h)
    if not t:
        die("torrent not found in qBittorrent")
    if t["progress"] < 1.0:
        die(f"download is only {t['progress'] * 100:.1f}% — run 'wait' first")
    # content_path may be a file (single-file torrent) or a directory
    # (multi-file torrent). Query the right level and accept a child path.
    is_dir = os.path.isdir(t["content_path"])
    folder = t["content_path"] if is_dir else (os.path.dirname(t["content_path"]) or QB_DOWNLOAD_DIR)
    items = radarr("GET", f"/api/v3/manualimport?folder={urllib.parse.quote(folder)}")
    if not isinstance(items, list):
        die(f"manualimport query failed: {items}")
    prefix = t["content_path"].rstrip("/") + "/"
    match = next((x for x in items if x["path"] == t["content_path"] or x["path"].startswith(prefix)), None)
    if not match:
        die(f"no ManualImport entry for {t['content_path']} in {folder}")
    movie_id = args.movie_id or (match.get("movie") or {}).get("id")
    if not movie_id:
        die("movie is not in Radarr yet. Add it in the UI (Add New) first; "
            "import needs an existing movie record.")
    before = radarr("GET", f"/api/v3/movie/{movie_id}")
    if before.get("hasFile"):
        print(f"already imported: {before.get('title')} hasFile=True "
              f"movieFileId={before.get('movieFileId')} - not queuing a duplicate")
        return
    before_file_id = before.get("movieFileId", 0)
    # POST /api/v3/manualimport only reprocesses. The real import is a command:
    # {name: ManualImport, files: [...], importMode: "auto"} (frontend JS).
    payload = {
        "name": "ManualImport",
        "files": [{
            "path": match["path"],
            "movieId": movie_id,
            "releaseGroup": match.get("releaseGroup"),
            "quality": match.get("quality"),
            "languages": match.get("languages"),
            "indexerFlags": match.get("indexerFlags", 0),
            "downloadId": "",
            "movieFileId": 0,
        }],
        "importMode": "auto",
    }
    result = radarr("POST", "/api/v3/command", payload)
    print(f"command queued: {result.get('name')} status={result.get('status')} "
          f"id={result.get('id')}")
    deadline = time.time() + min(TIMEOUT_SECONDS, 300)
    while time.time() < deadline:
        time.sleep(10)
        movie = radarr("GET", f"/api/v3/movie/{movie_id}")
        if movie.get("hasFile") and movie.get("movieFileId", 0) != before_file_id:
            mf = movie.get("movieFile") or {}
            print(f"imported: {movie.get('title')} hasFile=True "
                  f"movieFileId={movie.get('movieFileId')} file={mf.get('path')}")
            return
    die(f"movie {movie_id} still not imported after the command")


def cmd_check(args: argparse.Namespace) -> None:
    movie = radarr("GET", f"/api/v3/movie/{args.movie_id}")
    mf = movie.get("movieFile") or {}
    print(f"{movie.get('title')} ({movie.get('year')}) hasFile={movie.get('hasFile')} "
          f"movieFileId={movie.get('movieFileId')} dir={movie.get('path')} file={mf.get('path')}")


def cmd_probe(args: argparse.Namespace) -> None:
    import subprocess
    try:
        r = subprocess.run(
            ["ffprobe", "-v", "error", "-show_entries",
             "stream=codec_type,codec_name,width,height,avg_frame_rate,bit_rate,channels,channel_layout,color_primaries,color_transfer,color_space",
             "-show_entries", "stream_tags=language,title",
             "-show_entries", "format=bit_rate,size", "-of", "default=noprint_wrappers=1", args.path],
            capture_output=True, text=True, timeout=60)
    except subprocess.TimeoutExpired:
        die("ffprobe timed out")
    if r.returncode != 0:
        die(f"ffprobe failed: {r.stderr.strip()[:400]}")
    print(r.stdout)


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest="cmd", required=True)

    s = sub.add_parser("lookup"); s.add_argument("title"); s.set_defaults(fn=cmd_lookup)
    s = sub.add_parser("add"); s.add_argument("magnet"); s.set_defaults(fn=cmd_add)
    s = sub.add_parser("status"); s.add_argument("hash"); s.set_defaults(fn=cmd_status)
    s = sub.add_parser("wait"); s.add_argument("hash"); s.add_argument("--timeout", type=int, default=TIMEOUT_SECONDS); s.set_defaults(fn=cmd_wait)
    s = sub.add_parser("import"); s.add_argument("hash"); s.add_argument("--movie-id", type=int); s.set_defaults(fn=cmd_import)
    s = sub.add_parser("check"); s.add_argument("movie_id", type=int); s.set_defaults(fn=cmd_check)
    s = sub.add_parser("probe"); s.add_argument("path"); s.set_defaults(fn=cmd_probe)

    args = p.parse_args()
    args.fn(args)


if __name__ == "__main__":
    main()
