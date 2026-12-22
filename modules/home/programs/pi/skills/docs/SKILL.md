---
name: docs
description: Search the local documentation index (mcp__docs__* tools). Use before answering about or writing code for a library that is indexed there, and instead of web search for it.
---

# Local docs index

The `mcp__docs__*` tools search documentation indexed on this machine. It is faster and more exact than web search.

## Steps

1. Check the library list in the global AGENTS.md (or call `mcp__docs__list_libraries`). If the subject is a listed library, search the local index first; don't web search it.
2. Call `mcp__docs__search_docs` with `library`, a short English `query` worded the way the docs would say it (option, function or flag names, not a question), and `limit` 5 to 10.
3. When a passage is cut short, call `mcp__docs__read_page` with the same `library` and the result's url as `pathOrUrl`.
4. Nothing useful: rephrase once, or try a related library. For Nix: nixos-manual for options and modules, nix-manual for the CLI and language, nixpkgs-manual for builders, fetchers and overrides, nix-dev for tutorials.
5. The library is not indexed, or the index has nothing: the `mcp__context7__*` tools (current docs of many libraries, online). Resolve the library id, then query its docs with a specific question. Keep to a few calls per question.
6. Still nothing: say so, then use web search.

## Rules

- Answer from the passages and name the page url.
- Don't make up option names or flags the docs didn't show.
