---
name: graphviz
description: Make diagrams that hold up. Graphviz .dot for graphs (topology, dependencies, flow, schemas); hand-built SVG for sequences, timelines and axis layouts, with a tested dot fallback when the brief requires .dot. Covers the design system, layout recipes, typography, SVG/PNG export and checks.
---

# Diagrams

Pick the family first; the tool follows.

| The artifact | Tool | Why |
|---|---|---|
| graph: entities with arbitrary links (topology, dependencies, flow, state) | Graphviz `dot` | the layout is the hard part; the engine computes it |
| sequence, timeline, lifecycle: participants fixed, time down | hand-built SVG (Python) | the geometry is known; typography and spacing are the hard part, and dot does not expose them |
| chart: bars, lines, distributions | a chart tool, not a diagram | different job |

## Is it a graph?

A sequence diagram is formally a graph: participants are nodes, messages are edges. But dot's value is auto-layout. When the layout is already fixed by convention (lanes on x, time on y), dot only adds obstacles: spline edges, arbitrary label placement, no z-order, no line-height. Reach for dot when the structure is unknown; hand-write SVG when the geometry is known and the type is the point. If the brief requires a `.dot` source for a sequence, use the fixed-position `neato -n` fallback below; `dot` auto-layout bends the line.

PlantUML and Mermaid are not a shortcut: second syntax, worse typography, less control.

## Before drawing

Answer these before writing a line. If the request says only "a diagram", offer 2-3 one-line layouts and let the user pick.

1. What must the viewer see in three seconds?
2. Which family: graph, sequence, chart?
3. Who are the participants, and what does each element encode?
4. What is the exact text: names, messages, values?

## Design system

Fixed numbers, not taste. Deviate only with a reason recorded in the file header.

- Canvas 960-1200 wide, background `#1d2021`. Margins 64-96; one left margin shared by title, section labels and footer.
- Font: DejaVu Sans, set explicitly on **every** text element. Any serif in the export is a fallback bug.
- Scale: 26 title / 16 entity names / 14 message / 11 secondary / 10 section label (px; for Graphviz 20 / 12 / 11 / 8 / 8 pt, where 1 pt = 1.33 px at 96 dpi). The title is always the largest; entity names are bolder than message text.
- Leading: body 1.4-1.5; a display title block 1.15-1.25. A 26 px title and 16 px subtitle need about 34 px baseline gap, not 26. 1.0 is a bug.
- Rhythm: one row 88, gap between blocks >= 40.
- Alignment: one anchor per class. Prose and labels left-aligned to the margin; entity names centred on their lane; message blocks centred on the arrow span. Never centre everything.
- Corners square by default. Rounded only when the brief asks. No shadows, no gradients.
- Decoration only if it encodes a value. A dot on a lifeline reads as a node, not as a decoration.
- Arrows exactly horizontal between lanes, 1.3 px, filled head 9 x 6 at the receiving lane. No bends. In Graphviz: `penwidth=1.0`, `arrowsize=0.7`; lifelines solid `0.75-1.0 pt`.
- A message is one edge from lane to lane; the label goes above it. A text block that interrupts the line is a card in disguise, even with `color=none`.
- Arrow colour is the sender accent: client/PC `#fabd2f`, server `#d3869b`. Grey is for annotations, never for a directional message. A both-sides event uses two accents or a neutral bracket, not grey arrows.
- Colour: text `#ebdbb2`, secondary `#a89984`, dim `#928374`, faint `#665c54`, lines `#3c3836`; one accent per entity: PC `#fabd2f`, server `#d3869b`, DNS `#83a598`. Colour is never the only carrier of meaning.

## Graphviz

### Check syntax first

```sh
dot -Tdot map.dot -o /dev/null    # exit 1 and "syntax error in line N near 'X'"
```

Four mistakes cause most of these:

- `subgraph name { }` does not draw a box; the name must start with `cluster_`.
- an ID with a space must be quoted: `"API Gateway" [label="API"]`, not `API Gateway [...]`.
- attributes are comma separated: `node [shape=box, color=red]`.
- `->` only in `digraph`, `--` only in `graph`.

### Attribute scope

| Scope | Attributes |
|---|---|
| graph | `rankdir`, `ranksep`, `nodesep`, `newrank`, `splines`, `pad`, `label`, `labelloc`, `labeljust` |
| node | `shape`, `style`, `width`, `height`, `margin`, `fillcolor`, `color`, `penwidth`, `fontname`, `fontsize`, `fontcolor` |
| edge | `color`, `penwidth`, `arrowhead`, `arrowsize`, `arrowtail`, `style`, `weight`, `constraint`, `label`, `fontname`, `fontsize`, `fontcolor` |

A graph-only attribute on an edge is silently ignored: `splines=polyline` on an edge does nothing.

### Engines

| engine | use |
|---|---|
| `dot` | hierarchy, flow, dependency trees (default) |
| `neato` | relationship maps, fixed `pos` coordinates with `-n` |
| `fdp`, `sfdp` | larger undirected graphs |
| `twopi` | radial hierarchy |
| `circo` | circular relations |

Same syntax, another executable: `sfdp -Tsvg map.dot -o map.svg`. `rank`, `rankdir` and `rank=same` only shape `dot` layouts.

### Recipe: topology

Structure, not prose. Cards are allowed here.

```dot
digraph g {
  graph [rankdir=TB, bgcolor="#1d2021", pad=0.32, nodesep=0.45, ranksep=0.5,
         splines=spline, fontname="DejaVu Sans", fontsize=20, fontcolor="#ebdbb2",
         label=<<B>TITLE</B><BR/><FONT POINT-SIZE="8" COLOR="#a89984">subtitle</FONT>>,
         labelloc=t, labeljust=l]
  node [shape=plaintext, fontname="DejaVu Sans", fontsize=11, fontcolor="#ebdbb2"]
  edge [fontname="DejaVu Sans", fontsize=10, color="#665c54", penwidth=1.5, arrowsize=0.6]

  // cards: HTML table, one <TR> per line, CELLPADDING 5;
  // the header TD carries WIDTH, every row fills it
}
```

### Recipe: sequence

Fixed geometry, exact type. No boxes.

- Canvas 1040 wide; lanes at x = 250, 470, 850; left margin 96.
- Name 16 bold at y=170, sub 11 at y=192; lifeline 1 px solid from y=206.
- A message = horizontal arrow + title 14 at `y-16` + sub 11 at `y+22`; row height 88. The arrow is one edge from lane to lane; the title and sub sit above it, never inside the line.
- Phase brackets in the left margin: 1 px line, 10 px label, one bracket per protocol phase.
- A participant that stops early (DNS) ends its lifeline after its last message.
- Client-local work (render): self-loop 46 x 26 on the lane, label to its right.

For SVG, start from `references/sequence-template.py`: edit the CONFIG and ROWS blocks, run it, rasterise. For a `.dot` source, use the fixed-position recipe below.

```
python3 references/sequence-template.py > out.svg
nix shell nixpkgs#librsvg -c rsvg-convert -z 2 out.svg -o out.png
```

### Recipe: sequence in dot (only when .dot is required)

A sequence has known geometry. Do not use `dot` auto-layout for it: it routes the message edge around a text node or spacer, so the line bends even with `splines=line`, and the lane `x` drifts when row widths differ. Use `neato -n` with explicit `pos` coordinates. The `.dot` stays the source; `neato -n` is the renderer.

- One header per participant at the top; fixed lane `x` (for example 1.0 in and 10.0 in on an 11 in canvas).
- Every row has a line `y`. A message is one edge lane-to-lane at that `y`. A plaintext text node sits above the line: centre `x`, `y + 36 pt`. The text is not a card and does not touch the edge.
- Local work: a plaintext note next to the lane, above the row line, not centred between lanes.
- Both sides: a no-arrow edge at the row line, with the text above.
- The title is a plaintext node at the top left, not a graph label. The header, text and lane anchor nodes all have `pos="x,y!"`.
- `neato -n` uses the positions; the edges are straight; the lanes vertical.
- Canvas 11 x 10-11 in; at 96 dpi about 1050-1150 px wide; at 2x about 2100-2300. Body 11/8, title 20/12/8.
- Start from `references/sequence-dot-template.py`: edit `TITLE`, `SUB`, `CAPTION` and `ROWS`, run it, then render.

```
python3 references/sequence-dot-template.py > out.dot
neato -n -Tsvg out.dot -o out.svg
nix shell nixpkgs#librsvg -c rsvg-convert -z 2 out.svg -o out.png
```

Check `neato -n -Tplain out.dot`: every message edge has the same `y` at both ends; the text node sits above; the lane `x` is constant; the local note is at the lane side. The title node uses `CELLPADDING=4` and a blank `<TR><TD HEIGHT="14"></TD></TR>`; the text nodes use one `<TR>` per line, no `<BR/>`.

## Repetition: generate, do not hand-write

Seven near-identical rows are seven places to break a rewrite. Keep the content as data and render from it: `references/sequence-template.py` for SVG, `references/sequence-dot-template.py` for dot sequences. A rewrite then cannot lose a fontname or a row.

## Render

```sh
dot -Tsvg map.dot -o map.svg
dot -Tpng -Gdpi=192 map.dot -o map.png
dot -Tplain map.dot -o map.plain      # exact geometry, no pixels
neato -n -Tsvg map.dot -o map.svg     # fixed-pos sequence
neato -n -Tplain map.dot -o map.plain
```

`rsvg-convert` is not in PATH. For a crisp 2x PNG use `nix shell nixpkgs#librsvg -c rsvg-convert -z 2 map.svg -o map.png`.

`9-files/render-map.sh` is **ortho-only**: it runs `fix-arrows.py` and assumes `splines=ortho`. Do not use it for spline or hand-built SVG diagrams; run `dot` (or `neato -n` for fixed positions) + rsvg directly.

## Verify

Machine checks on the SVG (it is text):

- fonts: `grep -o 'font-family="[^"]*"' out.svg | sort | uniq -c` — only DejaVu Sans; Times/serif is a bug.
- scale: `grep -o 'font-size="[0-9.]*"' out.svg | sort -u` — the title must be the largest value.
- straight messages: a horizontal arrow has `y1 == y2`; a `C` in its path means it bends.
- dot geometry: `dot -Tplain out.dot` gives every box and edge point; `neato -n -Tplain out.dot` does the same for fixed-pos sequences.
- fixed sequence: `neato -n -Tplain` shows the same `x` for both lanes in every row, the same `y` at both ends of every message, and the text nodes above the lines.
- multiline HTML labels: no `<BR/>` inside a message or title block; one `<TR>` per line.
- title gap: caption baseline to the first lane header at least 40 px; the title/sub baseline gap 32-36 px for a 26 px title.
- colours: every directional arrow uses the sender accent; no grey directional arrows.
- local steps: the note sits next to its lane, not centred between lanes.

Visual checks against the design system, not "does it render":

- hierarchy: title > names > message > secondary.
- leading: body baselines at least 1.4 x font size; display title block 1.15-1.25.
- alignment: each class has one anchor; prose left edges line up.
- decoration: every dot, icon and colour encodes something.
- value test: remove the arrows and decoration; if nothing is lost, it is a list, not a diagram.

Then `read` the PNG at the intended size. Exit code 0 is not a visual pass. Also read a 2x crop of the arrow/lifeline junction, the title block and the local rows: that is where the gaps and the leading show.


## Pitfalls

- `splines` is a **graph** attribute; per-edge values are ignored.
- dot has no z-order: a node cannot be relied on to cover an edge. Do not design overlap.
- Missing `node [fontname="DejaVu Sans"]` sends HTML-label text to Times; the graph label keeps DejaVu, so the file looks half-right. Set the font on `node` and `edge`, not only on `graph`.
- HTML labels: `<BR/>` gives leading equal to the font size. For multi-line cards use one `<TR>` per line with `CELLPADDING`, not `<BR/>`.
- `shape=point` draws a 1.8 px dot. For an invisible anchor use `style=invis`, but that does not make it zero-size: the default is 0.05 in.
- A point anchor is 0.05 in by default; an arrowhead stops at its border, about 4.5 pt short of the lane centre. Set `width=0.01`, `height=0.01` and `headclip=false`; about 1.5 pt remains, which is invisible.
- `width` on a node is a minimum, not a maximum; content can grow the box. A fixed width only holds if the content fits.
- Fractional `POINT-SIZE` (9.5) can render as 9; use whole points.
- `labeljust=l` with a multi-line HTML graph label can misalign; use a left-aligned `<TABLE>`.
- For a fixed sequence, put the text in a plaintext node above the line, not in an edge label: dot routes the edge around the label and bends it. In `neato -n` the text node is separate and the edge is straight.
- dot auto-layout routes a same-rank edge around a spacer node; the line bends even with `splines=line`. For a fixed sequence use `neato -n` with `pos` instead of a spacer.
- The default arrowhead is 10 x 7 pt; set `arrowsize=0.7` for a 9 x 6 px head.
- A graph label with `<BR/>` has leading 1.0; use one `<TR>` per line and `CELLPADDING` 4-5.
- AGENTS must not send sequences to `render-map.sh`; it is ortho-only.
- A `.dot` header must include the `nix shell` for `rsvg-convert`; a bare `rsvg-convert` is not in PATH.
- `style=rounded` is a design decision, not a default.
- `splines=ortho` ignores ports (`a:n`, `a:s`) and edge labels. Do not add ports or labels to ortho edges.
- A fixed width on the outer `<TABLE>` alone leaves an empty strip inside a card. Put the width on the header `<TD>` and make every row fill it.
- `fix-arrows.py` snaps ortho tips to the card border; run it only on ortho SVG.
- A missing font silently falls back and changes metrics: set `fontname="DejaVu Sans"` everywhere.
- `-Gdpi` changes pixels, not layout. For a dense graph use `ranksep`, `nodesep`, `rank=same` and invisible edges, not smaller fonts.
- `newrank=true` changes how `rank=same` and clusters interact; keep it only when the layout needs it.
- `size` shrinks the whole graph; a cap that is too small makes every label unreadable.

## Errors

- `Warning: Orthogonal edges do not currently handle edge labels. Try using xlabels.` — remove labels from `splines=ortho` edges; ports (`:n`, `:s`) are ignored silently, so do not add them either.
- `Warning: node 'a', graph 'g' size too small for label` — let the node size itself or raise `width`/`height`, do not shrink the font.
- `Warning: <name> is not a known color` — check the colours page in the `graphviz` docs library instead of guessing.
- `syntax error in line N` — dot names the line; fix the quoting or the missing semicolon there.

## Look at it

- PNG: `read` the file. SVG is not reliably rendered by the read tool; rasterize first.
- HTML page that embeds the SVG: use the `web-screenshot` skill (Playwright MCP), then read the screenshot and the console.
- Attribute, shape, colour and output questions: the docs index has a `graphviz` library, search it before guessing.
