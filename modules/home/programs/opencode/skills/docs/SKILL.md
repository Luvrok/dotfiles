---
name: docs
description: Search the local documentation index (docs_* tools). Use before answering from memory about, searching the web for, or writing code for any library, tool or API — it may be indexed here; check the list instead of guessing, and instead of web search.
---

# Local docs index

The `docs_*` tools search documentation indexed on this machine. It is faster and more exact than web search.

## Steps

1. Call `docs_list_libraries` first — before answering from memory, and before `context7_*` or web search (Code Mode: `tools.docs.*` through the `execute` tool, namespace `docs`). Use only names from its answer; it is the live list of the index.
2. Call `docs_search_docs` with `library`, a short English `query` worded the way the docs would say it (option, function or flag names, not a question), and `limit` 5 to 10.
3. When a passage is cut short, call `docs_read_page` with the same `library` and the result's url as `pathOrUrl`.
4. Nothing useful: rephrase once, or try a related library. For Nix: nixos-manual for options and modules, nix-manual for the CLI and language, nixpkgs-manual for builders, fetchers and overrides, nix-dev for tutorials.
5. The library is not indexed, or the index has nothing: the `context7_*` tools (current docs of many libraries, online). Call `context7_resolve-library-id` with the library's name and your question, then `context7_query-docs` with the id it returns and a specific question. Keep to a few calls per question.
6. Still nothing: say so, then use web search.

## Rules

- Answer from the passages and name the page url.
- Don't make up option names or flags the docs didn't show.
- Don't answer library questions from memory while the index hasn't been checked this session, even when the answer seems obvious.
