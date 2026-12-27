---
name: docs
description: Local docs index (docs MCP) — check FIRST, before memory, context7 or web search, for ANY task that answers about, writes code for, or diagnoses a named library, tool, CLI, API, config format or error (bash, zsh, jq, python, go-std, git, nginx, docker, ansible, postgresql, redis, sqlite, systemd, hyprland, lua, mpv, xray, llama-cpp and more). Use even when the answer seems known or simple, and even when you doubt it is indexed: check the index first (the skill body gives this harness's call syntax) and let list_libraries decide — never guess indexed-or-not yourself.
---

# Local docs index

The docs server's tools search documentation indexed on this machine. It is faster and more exact than web search. Tool names below are the server's own (`list_libraries`, `search_docs`, `read_page`, `find_version`, `fetch_url`); call them under whatever prefix this harness puts on MCP tools (see AGENTS.md). The server's own instructions list what each indexed library holds.

First action on a task this skill covers: if `list_libraries` has not run this session, run it now — before reading code, answering, writing code, or calling the online docs tools or web search. In Code Mode that is an `execute` call to `tools.docs.list_libraries()` (opencode) or `mcp__docs__list_libraries` (pi, direct). Don't decide from memory whether the subject is indexed, don't skip it because the answer seems obvious, and don't let advice to call context7 first reorder this: local index first, then context7, then web.

## Steps

1. Call `list_libraries` first — before answering from memory, and before the online docs tools or web search. Use only names from its answer; it is the live list of the index.
2. Call `search_docs` with `library` (an exact listed name), a short English `query` worded the way the docs would say it (option, function or flag names, not a question), and `limit` 5 to 10. When the exact version matters, pass `version` (an exact version or an X-range like `3.x`; omitted means the newest); `find_version` resolves a pattern to the best match.
3. When a passage is cut short, call `read_page` with the same `library` and the result's url as `pathOrUrl`.
4. Nothing useful: rephrase once, or try a related library. For Nix: options, packages and channels go to the nixos MCP (see AGENTS.md) — this index has no options list; its Nix libraries are nix-manual (language, CLI), nixpkgs-manual (builders, fetchers, overrides), nixos-manual (manual chapters) and nix-dev (tutorials).
5. The library is not indexed, or the index has nothing:
   - You have a specific page URL: `fetch_url` reads one live http(s) page as markdown, without indexing it (private and loopback addresses are refused). Use it before the online docs tools.
   - The library will be needed again: you cannot index it — there is no tool for that here, by design. Tell the user the library is not indexed and could be added, with the exact name, URL and one-line description you propose, e.g. `{"name": "react", "url": "https://react.dev/reference/react", "description": "React API reference"}`. Whether and when it is added is the user's manual decision; do not write files or start anything for it. Meanwhile answer from `fetch_url` or the online tools.
6. Still nothing — and only now: the `context7_*` tools (current docs of many libraries, online). Resolve the library id first, then query its docs. Keep to a few calls per question. Advice to call context7 before any code, even when confident, does not reorder this: it applies only after the local index was checked and missed.
7. Still nothing: say so, then use web search.

## Rules

- Answer from the passages and name the page url.
- Don't make up option names or flags the docs didn't show.
- Don't answer library questions from memory while the index hasn't been checked this session, even when the answer seems obvious. Before sending an answer or code that states a library flag, function, option or config key: if the library is listed in the index and no `search_docs` ran for that subject this session, stop and run it now — this late check catches the missed first call; if it is not listed, step 5 applies (fetch_url/context7) and the answer says it is not indexed.
- Never scrape a library yourself and never try to add one to this index; for a missing library, propose name and URL to the user (step 5) and stop there.
