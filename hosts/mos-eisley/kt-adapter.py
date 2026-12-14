#!/usr/bin/env python3
"""Adapter from the kiss-translator "Custom" API spec to LibreTranslate.

kiss-translator >= 2.2.9 no longer runs custom Request/Response hook scripts,
and its Custom service type POSTs {text|texts, from, to} with the API key in
the Authorization header only. LibreTranslate reads q/source/target/api_key
from the request body and rate-limits keyless requests per IP (req-limit=5 on
jedha), so the extension got 429 "Slowdown" errors. This loopback listener
accepts the Custom spec, forwards to the LibreTranslate tunnel port and maps
the bearer key to LibreTranslate's api_key field, so the request is limited
by the key (2000/min) instead of by IP.

Stdlib only on purpose: no package to build, nothing to keep in sync with
either upstream. Response shapes follow kiss-translator's parseCustomizeResponse:
{"translations": [{"text", "src"}]} for batch, {"text", "src"} for single.
"""

import json
import os
import sys
import time
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LT_URL = os.environ.get("KT_LT_URL", "http://127.0.0.1:5389/translate")
LT_TIMEOUT = 600  # seconds; a cold argos batch on the i5 can take minutes
MAX_BODY = 8 * 1024 * 1024  # one page's segments; nginx allows any body size


def lt_lang(value):
    # extension codes carry regions (zh-CN); LibreTranslate wants base iso
    if not value or value == "auto":
        return "auto"
    return value.split("-")[0]


def src_for(codes, index, fallback):
    # single: {"confidence", "language"} or a bare code; batch: list of those
    value = None
    if isinstance(codes, list):
        if index < len(codes):
            value = codes[index]
    elif codes is not None:
        value = codes
    if isinstance(value, dict):
        value = value.get("language")
    return value or fallback


class Server(ThreadingHTTPServer):
    daemon_threads = True
    # the extension sends up to 10 batches at once; the default backlog is 5
    request_queue_size = 64


class Handler(BaseHTTPRequestHandler):
    server_version = "kt-adapter"
    # keep-alive: nginx uses proxy_http_version 1.1, one connection per page
    protocol_version = "HTTP/1.1"

    def send_json(self, status, payload):
        body = json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)
        return status

    def log_message(self, fmt, *args):
        pass  # one line per request from do_POST instead

    def do_POST(self):
        started = time.monotonic()
        status = 400
        try:
            length = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            length = 0
        if length > MAX_BODY:
            self.send_json(413, {"error": "request body too large"})
            return
        try:
            body = json.loads(self.rfile.read(length) or b"{}")
        except Exception:
            self.send_json(400, {"error": "invalid json body"})
            return
        texts = body.get("texts")
        batch = isinstance(texts, list)
        if not batch:
            texts = [body["text"]] if body.get("text") else None
        if not texts:
            self.send_json(400, {"error": "missing text/texts parameter"})
            return
        # without a key LibreTranslate limits anonymous requests per IP, and
        # every request through the tunnel arrives from 127.0.0.1, so the whole
        # server shares one 5/min bucket; fail loudly instead of 429 later
        auth = self.headers.get("Authorization") or ""
        scheme, _, token = auth.partition(" ")
        key = token.strip() if scheme.lower() == "bearer" else ""
        if not key:
            self.send_json(
                401, {"error": "API key required: set the Key field in the extension"}
            )
            return
        payload = {
            "q": texts if batch else texts[0],
            "source": lt_lang(body.get("from")),
            "target": lt_lang(body.get("to")),
            "format": "text",
            "api_key": key,
        }
        request = urllib.request.Request(
            LT_URL,
            data=json.dumps(payload).encode(),
            headers={"Content-Type": "application/json"},
        )
        try:
            with urllib.request.urlopen(request, timeout=LT_TIMEOUT) as response:
                status = response.status
                data = json.loads(response.read() or b"{}")
        except urllib.error.HTTPError as error:
            status = error.code
            try:
                data = json.loads(error.read() or b"{}")
            except Exception:
                data = {}
            self.send_json(status, {"error": data.get("error") or "upstream error"})
            return
        except Exception as error:
            self.send_json(502, {"error": str(error)})
            return
        translated = data.get("translatedText")
        if status != 200 or translated is None:
            self.send_json(status, {"error": data.get("error") or "upstream error"})
            return
        source = payload["source"]
        codes = data.get("detectedLanguage")
        if batch:
            items = translated if isinstance(translated, list) else [translated]
            result = {
                "translations": [
                    {"text": text, "src": src_for(codes, i, source)}
                    for i, text in enumerate(items)
                ]
            }
        else:
            result = {"text": translated, "src": src_for(codes, 0, source)}
        status = self.send_json(200, result)
        print(
            "kt-adapter %s -> %d %dms %s"
            % (
                "batch" if batch else "single",
                status,
                (time.monotonic() - started) * 1000,
                self.path,
            ),
            file=sys.stderr,
            flush=True,
        )


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 5391
    Server(("127.0.0.1", port), Handler).serve_forever()


if __name__ == "__main__":
    main()
