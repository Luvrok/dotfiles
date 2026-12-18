#!/usr/bin/env python3
"""Sequence-diagram template: hand-built SVG with exact typography.

Copy next to the diagram, edit CONFIG, run:
    python3 sequence-template.py > out.svg
    nix shell nixpkgs#librsvg -c rsvg-convert -z 2 out.svg -o out.png

Design system (do not drift):
  title 26 bold / names 16 bold / messages 14 / secondary 11 / phase 10
  rows 88 apart; message title 16 above the arrow, sub 22 below
  no boxes, no radius, no dots; arrows exactly horizontal
  every text element names DejaVu Sans
"""
import html
import sys

# --- CONFIG ------------------------------------------------------------------
TITLE = "HOME PC ↔ SERVER / SITE"
SUBTITLE = "one request, from a typed URL to a rendered page"
FOOTER = ("One TCP connection · one TLS session · one HTTP exchange · "
          "session keys die with the connection")

BG, FG, SEC, DIM, FAINT = "#1d2021", "#ebdbb2", "#a89984", "#928374", "#665c54"
LIFE, ARROW = "#3c3836", "#a89984"

# (x, name, sub, accent, last_row or None)
PARTICIPANTS = [
    (250, "HOME PC", "browser", "#fabd2f", None),
    (470, "DNS", "resolver", "#83a598", 1),
    (850, "SERVER / SITE", "public origin", "#d3869b", None),
]

# (phase, from_index, to_index, title, sub); from == to is a local step
ROWS = [
    ("DNS", 0, 1, "DNS query", "example.com · A record"),
    ("DNS", 1, 0, "DNS answer", "93.184.216.34 · TTL 3600"),
    ("TCP", 0, 2, "TCP SYN", "destination port 443"),
    ("TCP", 2, 0, "SYN-ACK", "connection established"),
    ("TLS", 0, 2, "TLS ClientHello", "SNI · key_share · ALPN"),
    ("TLS", 2, 0, "ServerHello · Certificate · Finished",
     "cipher suite · cert chain · key exchange"),
    ("HTTP", 0, 2, "HTTP GET /index.html", "encrypted with the session keys"),
    ("HTTP", 2, 0, "200 OK", "HTML · CSS · JS · images"),
    ("LOCAL", 0, 0, "Page rendered", "DOM · styles · paint"),
]

# --- LAYOUT ------------------------------------------------------------------
W = 1040
MARGIN = 96
TITLE_Y, SUBTITLE_Y = 62, 88
NAME_Y, NAME_SUB_Y, LIFE_TOP = 170, 192, 206
ROW0, STEP = 300, 88
H = ROW0 + (len(ROWS) - 1) * STEP + 120
LIFE_BOTTOM = ROW0 + (len(ROWS) - 1) * STEP + 40


def row_y(i):
    return ROW0 + i * STEP


def esc(s):
    return html.escape(s, quote=False)


def text(x, y, s, size=13, fill=FG, weight="normal", anchor="middle", ls=None):
    extra = f' letter-spacing="{ls}"' if ls is not None else ""
    return (f'<text x="{x}" y="{y}" font-family="DejaVu Sans" font-size="{size}" '
            f'font-weight="{weight}" fill="{fill}" text-anchor="{anchor}"{extra}>'
            f'{esc(s)}</text>')


def arrow(x1, x2, y):
    d = 1 if x2 > x1 else -1
    base = x2 - 9 * d
    tri = f"{x2},{y} {base},{y - 4.5} {base},{y + 4.5}"
    return (f'<line x1="{x1}" y1="{y}" x2="{base}" y2="{y}" '
            f'stroke="{ARROW}" stroke-width="1.3"/>'
            f'<polygon points="{tri}" fill="{ARROW}"/>')


def self_loop(x, y):
    r, d = 46, 26
    pts = f"{x},{y} {x + r},{y} {x + r},{y + d} {x + 8},{y + d}"
    tri = f"{x},{y + d} {x + 9},{y + d - 4.5} {x + 9},{y + d + 4.5}"
    return (f'<polyline points="{pts}" fill="none" stroke="{ARROW}" stroke-width="1.3"/>'
            f'<polygon points="{tri}" fill="{ARROW}"/>')


out = []
out.append(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" '
           f'viewBox="0 0 {W} {H}">')
out.append(f'<rect width="{W}" height="{H}" fill="{BG}"/>')

# title block
out.append(text(MARGIN, TITLE_Y, TITLE, size=26, weight="bold", anchor="start"))
out.append(text(MARGIN, SUBTITLE_Y, SUBTITLE, size=13, fill=SEC, anchor="start"))

# participants
for x, name, sub, accent, last in PARTICIPANTS:
    out.append(text(x, NAME_Y, name, size=16, weight="bold", fill=accent))
    out.append(text(x, NAME_SUB_Y, sub, size=11, fill=DIM))

# lifelines
for x, name, sub, accent, last in PARTICIPANTS:
    end = LIFE_BOTTOM if last is None else row_y(last) + 26
    out.append(f'<line x1="{x}" y1="{LIFE_TOP}" x2="{x}" y2="{end}" '
               f'stroke="{LIFE}" stroke-width="1" stroke-dasharray="3 5"/>')

# messages
for i, (phase, a, b, title, sub) in enumerate(ROWS):
    y = row_y(i)
    if a == b:
        x = PARTICIPANTS[a][0]
        out.append(self_loop(x, y))
        out.append(text(x + 64, y + 12, title, size=14, anchor="start"))
        out.append(text(x + 64, y + 30, sub, size=11, fill=DIM, anchor="start"))
    else:
        x1, x2 = PARTICIPANTS[a][0], PARTICIPANTS[b][0]
        mid = (x1 + x2) / 2
        out.append(arrow(x1, x2, y))
        out.append(text(mid, y - 16, title, size=14))
        out.append(text(mid, y + 22, sub, size=11, fill=DIM))

# phase brackets: contiguous rows with the same phase
groups = []
for i, (phase, *_rest) in enumerate(ROWS):
    if not groups or groups[-1][0] != phase:
        groups.append([phase, i, i])
    else:
        groups[-1][2] = i

for phase, first, last in groups:
    top = row_y(first) - 30
    bottom = row_y(last) + 26
    out.append(f'<line x1="{MARGIN}" y1="{top}" x2="{MARGIN}" y2="{bottom}" '
               f'stroke="{LIFE}" stroke-width="1"/>')
    out.append(f'<line x1="{MARGIN}" y1="{top}" x2="{MARGIN + 6}" y2="{top}" '
               f'stroke="{LIFE}" stroke-width="1"/>')
    out.append(f'<line x1="{MARGIN}" y1="{bottom}" x2="{MARGIN + 6}" y2="{bottom}" '
               f'stroke="{LIFE}" stroke-width="1"/>')
    out.append(text(MARGIN, top - 8, phase, size=10, fill=FAINT, anchor="start", ls=1.3))

# footer
out.append(text(MARGIN, H - 42, FOOTER, size=11, fill=FAINT, anchor="start"))

out.append('</svg>')
sys.stdout.write("\n".join(out) + "\n")
