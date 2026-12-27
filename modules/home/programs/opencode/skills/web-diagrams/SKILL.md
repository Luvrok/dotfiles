---
name: web-diagrams
description: Build diagrams and dashboards as web pages: HTML/CSS cards, Chart.js charts, Cytoscape.js graphs and hand-built SVG sequences, rendered to PNG with Playwright. Use for schemas, network maps, dependencies, flows, dashboards, infographics, stat cards, card grids, timelines, and and legacy .dot diagrams that should be ported.
---

# Web diagrams

The browser is the layout engine. Build a page, render it, inspect the PNG. Graphviz is not used.

## Pick the family

| The artifact | Build it with | Why |
|---|---|---|
| Cards, stats, dashboard, infographic | HTML + CSS grid | text layout, padding and line-height are native |
| Topology, dependencies, flow, schema | Cytoscape.js with the `dagre` layout | graph layout is the hard part; the library computes it |
| Sequence, timeline, fixed geometry | hand-built SVG or HTML | the geometry is known; typography is the point |
| One chart inside a card or dashboard | Chart.js | data mapping, not diagram layout |

A card dashboard is not a graph. Do not draw a grid of cards with a graph engine. A topology diagram is not a card grid. Do not hand-place nodes that a layout engine can place.

## Design contract

These are defaults. A project may override them in one `:root` block; no other values.

- Spacing: 4, 8, 12, 16, 24, 32, 48. Gaps 16 or 24; card padding 12 or 16; page padding 32.
- Type: 28 title / 16 section / 13 body / 11 small. Title leading 1.15, body 1.45. One family, `DejaVu Sans`, unless the project names another.
- Colour: `#1d2021` background, `#282828` surface, `#ebdbb2` text, `#a89984` muted, `#3c3836` line. At most three accents: `#b8bb26`, `#fabd2f`, `#83a598`.
- Cards: 1px border, radius 6, no shadow, no gradient. The title sits inside the border.
- Numbers: `font-variant-numeric: tabular-nums`. Right-align numbers in rows, left-align prose.
- One accent per family; colour never carries meaning alone.
- A group with a title and a border is one card. Do not mix an outside section label with an inside card title.

## Cards and dashboards

Start from `references/cards.html`: a header, a Chart.js bar and a card grid. Replace the `DATA` array; the cards and the chart both come from it. Do not hand-write each card.

- One data array, one render function. A number changes in one place.
- The chart is optional. If the cards already show the numbers, a chart must add ranking or comparison, not repeat every value.
- Fixed width only on the page, not on cards. Use `grid-template-columns: repeat(3, minmax(0, 1fr))`; let text wrap.
- `line-height: 1.45` on body, `1.15` on the title. Never a `<br>` between label and value; use separate rows with a gap.
- Padding 12 or 16 on every side. If a card looks narrow, raise the padding or the column width, do not shrink the text.
- At most three accents. Everything else is text, muted text, line or surface.

## Graphs

Start from `references/graph.html`: Cytoscape.js plus `dagre`, with the palette and the type from the contract. Replace `ELEMENTS` and the layout options.

- `dagre` for DAGs and hierarchies; `breadthfirst` or `cose` when the graph has no direction.
- Node labels wrap: `text-wrap: wrap`, `text-max-width` 140-180, `padding` 10.
- Edge labels only when they carry a value. In `dagre` they sit on the edge; keep them short.
- Run `cy.fit(undefined, 30)` after layout. Check that every node's bounding box is inside the container.
- If nodes must be rich HTML cards inside a computed layout, use ELK.js and absolutely positioned divs; that is a separate, larger build. Do not fake it with Cytoscape labels.

## Sequences and timelines

Fixed geometry: hand-build the SVG. `references/sequence-template.py` is the starting point; edit `CONFIG` and `ROWS`. No graph engine, no auto-layout.

## Render

Use the `web-screenshot` skill (Playwright MCP, `file://` allowed), not a local browser. Tool names below are the server's own; call them under whatever prefix this harness puts on MCP tools.

1. `browser_navigate` to the absolute `file://` path.
2. Wait for fonts and drawing: `document.fonts.ready`, then the page's `window.__ready` flag (the templates set it after the chart or layout).
3. `browser_take_screenshot` with `target: "#canvas"`, `scale: "device"` and a filename.
4. Read the PNG. A 200 response or an exit code is not a visual pass.

## Check

Before saying it is ready:

- Console: `browser_console_messages {level: "error"}` is empty.
- Overflow: for every `.card`, `scrollWidth <= clientWidth` and `scrollHeight <= clientHeight`.
- Padding: computed `padding` on `.card` is 12px or 16px on all sides.
- Leading: computed `line-height` / `font-size` is at least 1.4 on body text.
- Colours: at most three accent values are used.
- Titles: every bordered block contains its title; no section label sits outside a card that it names.
- Edges: no text touches or crosses a border; no node or label is clipped by the canvas.
- Hierarchy: the title is the largest text; the main number is readable in three seconds.
- Read the PNG at 100% and a 2x crop of the title, a card edge and the chart or graph labels.

## Pitfalls

- CDN scripts are a dependency: pin the major version, and vendor the file if the page must render offline.
- Chart.js and Cytoscape draw asynchronously. `animation: false` and a `window.__ready` flag; do not screenshot on `load` alone.
- `file://` blocks some fonts and modules; use classic scripts and local or HTTPS fonts.
- Canvas text is raster. For a PNG it is fine; for selectable text in Obsidian, hand-build SVG or use HTML text.
- A fixed card height clips long text. Let the card grow; fix the column width instead.
- `100vh` in a screenshot page is the viewport, not the content. Size the page by its content.
- A chart with one bar per card repeats the cards. Use the chart for ranking or a second dimension.
- Do not use a graph layout for a card grid, and do not hand-place nodes for a graph.
