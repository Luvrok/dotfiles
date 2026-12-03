#!/usr/bin/env python3
"""Generate a fixed-position .dot sequence diagram (neato -n).

Edit TITLE/SUB/CAPTION and ROWS, then:
  python3 sequence-dot-template.py > out.dot
  neato -n -Tsvg out.dot -o out.svg
  nix shell nixpkgs#librsvg -c rsvg-convert -z 2 out.svg -o out.png

Why neato -n: a sequence has known geometry (lanes on x, time on y). `dot`
auto-layout routes edges around nodes and labels, so the message line bends
and the lane x drifts. With fixed `pos` coordinates the line is exactly
horizontal, the text sits above it, and the lanes are vertical. The .dot file
is still the source; `neato -n` is the renderer.
"""
from html import escape

BG = "#1d2021"
TEXT = "#ebdbb2"
SECONDARY = "#a89984"
DIM = "#928374"
LINE = "#3c3836"
CLIENT = "#fabd2f"
SERVER = "#d3869b"
NEUTRAL = "#665c54"

TITLE = "TLS 1.3 Key Exchange"
SUB = "ECDHE · 1-RTT"
CAPTION = "Handshake only · no DNS / TCP / HTTP"

# points, 1 in = 72 pt; canvas 11 x 9.5 in
CANVAS_W = 792
CANVAS_H = 790
LANE_C = 72
LANE_S = 720
TITLE_CX = 201.6
TITLE_CY = 100
HEADER_Y = 175
ROW0 = 285
ROW_PITCH = 76
TEXT_DY = 36
NOTE_DY = 40
NOTE_CX = 208.8
NOTE_W = 230.4

# kind: message | local | both
# sender: client | server (message only)
ROWS = [
    dict(kind="message", sender="client",
         tag="PLAINTEXT · CLIENT → SERVER", accent=CLIENT,
         title="ClientHello",
         subs=["supported versions · cipher suites · SNI", "random · key share"]),
    dict(kind="message", sender="server",
         tag="PLAINTEXT · SERVER → CLIENT", accent=SERVER,
         title="ServerHello",
         subs=["chosen version · cipher suite · random · key share"]),
    dict(kind="both",
         tag="LOCAL · BOTH SIDES", accent=DIM,
         title="ECDHE shared secret",
         subs=["own private + other's public · never over the network",
               "HKDF + randoms → handshake keys · separate per direction"]),
    dict(kind="message", sender="server",
         tag="ENCRYPTED · SERVER → CLIENT", accent=SERVER,
         title="Certificate + signature",
         subs=["cert binds public key to domain", "signature over the transcript"]),
    dict(kind="message", sender="server",
         tag="ENCRYPTED · SERVER → CLIENT", accent=SERVER,
         title="Finished (server)",
         subs=["checks integrity · server confirms the transcript"]),
    dict(kind="local",
         tag="LOCAL · CLIENT", accent=DIM,
         title="Certificate verified",
         subs=["chain to root · validity · domain name"]),
    dict(kind="message", sender="client",
         tag="ENCRYPTED · CLIENT → SERVER", accent=CLIENT,
         title="Finished (client)",
         subs=["client confirms · handshake wasn't tampered"]),
]


def label_table(tag, title, subs, accent, align="CENTER"):
    rows = [
        f'<TR><TD ALIGN="{align}"><FONT POINT-SIZE="8" COLOR="{accent}"><B>{escape(tag)}</B></FONT></TD></TR>',
        f'<TR><TD ALIGN="{align}"><FONT POINT-SIZE="11" COLOR="{TEXT}"><B>{escape(title)}</B></FONT></TD></TR>',
    ]
    for line in subs:
        rows.append(
            f'<TR><TD ALIGN="{align}"><FONT POINT-SIZE="8" COLOR="{SECONDARY}">{escape(line)}</FONT></TD></TR>'
        )
    return (
        '<<TABLE BORDER="0" CELLBORDER="0" CELLSPACING="0" CELLPADDING="2">'
        + "".join(rows)
        + "</TABLE>>"
    )


def pos(x, y):
    return f'pos="{x:.2f},{y:.2f}!"'


def main():
    out = []
    add = out.append
    add("digraph sequence {")
    add("  graph [bgcolor=\"%s\", pad=\"0.9\", splines=line,"
        " fontname=\"DejaVu Sans\", fontsize=8, fontcolor=\"%s\"]" % (BG, TEXT))
    add("  node [shape=plaintext, style=solid, fontname=\"DejaVu Sans\", fontcolor=\"%s\"]" % TEXT)
    add("  edge [fontname=\"DejaVu Sans\", fontsize=8]")
    add("")

    title_label = (
        '<<TABLE BORDER="0" CELLBORDER="0" CELLSPACING="0" CELLPADDING="4">'
        f'<TR><TD ALIGN="LEFT"><B><FONT POINT-SIZE="20" COLOR="{TEXT}">{escape(TITLE)}</FONT></B></TD></TR>'
        f'<TR><TD ALIGN="LEFT"><FONT POINT-SIZE="12" COLOR="{SECONDARY}">{escape(SUB)}</FONT></TD></TR>'
        f'<TR><TD ALIGN="LEFT"><FONT POINT-SIZE="8" COLOR="{DIM}">{escape(CAPTION)}</FONT></TD></TR>'
        '<TR><TD HEIGHT="14"></TD></TR>'
        "</TABLE>>"
    )
    add(f"  title [{pos(TITLE_CX, CANVAS_H - TITLE_CY)}, label={title_label}];")
    add("")

    add(f"  hdr_c [{pos(LANE_C, CANVAS_H - HEADER_Y)}, label=<<TABLE BORDER=\"0\" CELLBORDER=\"0\" CELLSPACING=\"0\" CELLPADDING=\"2\">"
        f"<TR><TD><B><FONT POINT-SIZE=\"12\" COLOR=\"{CLIENT}\">CLIENT</FONT></B></TD></TR>"
        f"<TR><TD><FONT POINT-SIZE=\"8\" COLOR=\"{SECONDARY}\">browser</FONT></TD></TR></TABLE>>];")
    add(f"  hdr_s [{pos(LANE_S, CANVAS_H - HEADER_Y)}, label=<<TABLE BORDER=\"0\" CELLBORDER=\"0\" CELLSPACING=\"0\" CELLPADDING=\"2\">"
        f"<TR><TD><B><FONT POINT-SIZE=\"12\" COLOR=\"{SERVER}\">SERVER</FONT></B></TD></TR>"
        f"<TR><TD><FONT POINT-SIZE=\"8\" COLOR=\"{SECONDARY}\">site</FONT></TD></TR></TABLE>>];")
    add("")

    line_ys = []
    for i, row in enumerate(ROWS, 1):
        y_top = ROW0 + (i - 1) * ROW_PITCH
        line_y = CANVAS_H - y_top
        text_y = line_y + TEXT_DY
        line_ys.append(line_y)

        add(f"  l{i} [shape=point, style=invis, width=0.01, height=0.01, {pos(LANE_C, line_y)}];")
        add(f"  s{i} [shape=point, style=invis, width=0.01, height=0.01, {pos(LANE_S, line_y)}];")
        if row["kind"] == "local":
            add(f"  note{i} [{pos(NOTE_CX, line_y + NOTE_DY)}, label={label_table(row['tag'], row['title'], row['subs'], row['accent'], 'LEFT')}];")
        else:
            add(f"  t{i} [{pos((LANE_C + LANE_S) / 2, text_y)}, label={label_table(row['tag'], row['title'], row['subs'], row['accent'])}];")
        add("")

    for i, row in enumerate(ROWS, 1):
        if row["kind"] == "both":
            add(f"  l{i} -> s{i} [color=\"{NEUTRAL}\", penwidth=0.8, arrowhead=none, headclip=false];")
        elif row["kind"] == "message":
            if row["sender"] == "client":
                add(f"  l{i} -> s{i} [color=\"{row['accent']}\", penwidth=1.0, arrowsize=0.7, headclip=false];")
            else:
                add(f"  s{i} -> l{i} [color=\"{row['accent']}\", penwidth=1.0, arrowsize=0.7, headclip=false];")

    add("")
    add(f"  hdr_c -> l1 [color=\"{LINE}\", penwidth=0.8, arrowhead=none];")
    add(f"  hdr_s -> s1 [color=\"{LINE}\", penwidth=0.8, arrowhead=none];")
    for i in range(1, len(ROWS)):
        add(f"  l{i} -> l{i + 1} [color=\"{LINE}\", penwidth=0.8, arrowhead=none];")
        add(f"  s{i} -> s{i + 1} [color=\"{LINE}\", penwidth=0.8, arrowhead=none];")
    add("}")
    print("\n".join(out))


if __name__ == "__main__":
    main()
