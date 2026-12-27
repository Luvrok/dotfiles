---
name: docs
description: Search the local documentation index (the docs server's tools). Use before answering from memory about, searching the web for, or writing code for any library, tool or API — it may be indexed here; check the list instead of guessing, and instead of web search.
---

# Local docs index

The docs server's tools search documentation indexed on this machine. It is faster and more exact than web search. Tool names below are the server's own (`list_libraries`, `search_docs`, `read_page`, `find_version`, `fetch_url`); call them under whatever prefix this harness puts on MCP tools (see AGENTS.md). The server's own instructions list what each indexed library holds.

## Steps

1. Call `list_libraries` first — before answering from memory, and before the online docs tools or web search. Use only names from its answer; it is the live list of the index.
2. Call `search_docs` with `library` (an exact listed name), a short English `query` worded the way the docs would say it (option, function or flag names, not a question), and `limit` 5 to 10. When the exact version matters, pass `version` (an exact version or an X-range like `3.x`; omitted means the newest); `find_version` resolves a pattern to the best match.
3. When a passage is cut short, call `read_page` with the same `library` and the result's url as `pathOrUrl`.
4. Nothing useful: rephrase once, or try a related library. For Nix: nixos-manual for options and modules, nix-manual for the CLI and language, nixpkgs-manual for builders, fetchers and overrides, nix-dev for tutorials.
5. The library is not indexed, or the index has nothing:
   - You have a specific page URL: `fetch_url` reads one live http(s) page as markdown, without indexing it (private and loopback addresses are refused). Use it before the online docs tools.
   - The library will be needed again: you cannot index it — there is no tool for that here, by design. Tell the user the library is not indexed and could be added, with the exact name, URL and one-line description you propose, e.g. `{"name": "react", "url": "https://react.dev/reference/react", "description": "React API reference"}`. Whether and when it is added is the user's manual decision; do not write files or start anything for it. Meanwhile answer from `fetch_url` or the online tools.
6. Still nothing: the `context7_*` tools (current docs of many libraries, online). Resolve the library id first, then query its docs. Keep to a few calls per question.
7. Still nothing: say so, then use web search.

## Rules

- Answer from the passages and name the page url.
- Don't make up option names or flags the docs didn't show.
- Don't answer library questions from memory while the index hasn't been checked this session, even when the answer seems obvious.
- Never scrape a library yourself and never try to add one to this index; for a missing library, propose name and URL to the user (step 5) and stop there.
