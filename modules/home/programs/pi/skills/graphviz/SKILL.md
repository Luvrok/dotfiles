---
name: graphviz
description: Write, render, debug and visually verify Graphviz .dot diagrams: schemas, network maps, flowcharts, layout fixes, SVG/PNG export, clipped labels, arrowheads and ortho edges. Use whenever a task involves graphviz, dot files or diagrams-as-code.
---

# Graphviz

`dot` and DejaVu Sans are installed. Keep the `.dot` next to its exports: the source is the artifact, the SVG and PNG are builds.

## Check syntax first

```sh
dot -Tdot map.dot -o /dev/null    # exit 1 and "syntax error in line N near 'X'"
```

Four mistakes cause most of these:

- `subgraph name { }` does not draw a box; the name must start with `cluster_`.
- an ID with a space must be quoted: `"API Gateway" [label="API"]`, not `API Gateway [...]`.
- attributes are comma separated: `node [shape=box, color=red]`.
- `->` only in `digraph`, `--` only in `graph`.

## Engines

| engine | use |
|---|---|
| `dot` | hierarchy, flow, dependency trees (default) |
| `neato` | relationship maps, fixed `pos` coordinates with `-n` |
| `fdp`, `sfdp` | larger undirected graphs |
| `twopi` | radial hierarchy |
| `circo` | circular relations |

Same syntax, another executable: `sfdp -Tsvg map.dot -o map.svg`. `rank`, `rankdir` and `rank=same` only shape `dot` layouts.

## Render

```sh
dot -Tsvg map.dot -o map.raw.svg
dot -Tpng -Gdpi=192 map.dot -o map.png
dot -Tplain map.dot -o map.plain      # exact geometry, no pixels
```

Always read stderr. Font substitution, clipped labels and "size too small" are warnings with real visual consequences, even when the exit code is 0.

`rsvg-convert` is not in PATH. For a crisp 2x PNG use `nix shell nixpkgs#librsvg -c rsvg-convert -z 2 map.svg -o map.png`, or `dot -Tpng -Gdpi=192`.

The vault pipeline is `~/HOME/wizzard/Holocron/9-files/render-map.sh <name>`: dot → `fix-arrows.py` → rsvg at 2x, writing `<name>.svg` and `<name>.png`. Use it for maps in `9-files/` instead of inventing another pipeline.

## Verify

1. Render a PNG and open it with `read`. Judge the picture, not the source.
2. Look for clipped text at the canvas edge, labels over edges, arrowheads short of or inside the border, unreadable 10 pt text, empty strips inside cards, overlapping nodes.
3. `dot -Tplain` gives node boxes and edge points when a label looks clipped and the cause is unclear.
4. Fix one thing, re-render, look again. Do not call a diagram ready without looking at it.

## Pitfalls

- `splines=ortho` ignores ports (`a:n`, `a:s`) and edge labels. Do not add ports or labels to ortho edges; dot picks the border itself.
- HTML-like labels: a fixed width on the outer `<TABLE>` alone leaves an empty strip inside a card. Put the width on the header `<TD>` and make every row fill it.
- `fix-arrows.py in.svg out.svg` snaps ortho arrow tips to the card border with a 5 pt gap. Run it on the SVG before rasterizing; it leaves tips deep inside a card alone.
- A missing font silently falls back and changes metrics: set `fontname="DejaVu Sans"` everywhere.
- `-Gdpi` changes pixels, not layout. For a dense graph use `ranksep`, `nodesep`, `rank=same` and invisible edges, not smaller fonts.
- `newrank=true` changes how `rank=same` and clusters interact; keep it only when the layout needs it.
- `size` shrinks the whole graph; a cap that is too small makes every label unreadable.

## Errors

- `Warning: Orthogonal edges do not currently handle edge labels. Try using xlabels.` — remove labels from `splines=ortho` edges; ports (`:n`, `:s`) are ignored silently, so do not add them either. Check the picture if you try `xlabel`.
- `Warning: node 'a', graph 'g' size too small for label` — the node is smaller than its text; let it size itself or raise `width`/`height`, do not shrink the font.
- `Warning: <name> is not a known color` — check the colours page in the `graphviz` docs library instead of guessing.
- `syntax error in line N` — dot names the line; fix the quoting or the missing semicolon there, not the whole file.

## Look at it

- PNG: `read` the file. SVG is not reliably rendered by the read tool, rasterize first.
- HTML page that embeds the SVG: use the `web-screenshot` skill (Playwright MCP), then read the screenshot and the console.
- Attribute, shape, colour and output questions: the docs index has a `graphviz` library, search it before guessing.
