# Global rules

- Reply in the language of the user's message, usually Russian. Code, comments and commit messages stay in English.
- Be brief and direct: no intro, no praise, no summary of what you are about to do. Say plainly when you don't know something or when a step failed.
- Don't make up flags, options, APIs or facts. Check them in the docs, the code or with a search first.

## The machine

- It runs NixOS. There is no apt or pacman, `pip install` and `npm -g` don't work. Run a missing program with `nix shell nixpkgs#<package> -c <command>`.
- The system and home config is a flake in `~/HOME/infra/dotfiles`. Files in `/etc` and links into `/nix/store` are read-only, change the flake instead.
- Don't run `nixos-rebuild`, `nix flake update` or `sudo`. Tell the user what to run.

## Tools

- Serena: the `serena` MCP server is always available with LSP servers for this repo (qml, nix, bash, python, go, etc.). It is the preferred way to explore and change code: `serena_initial_instructions` at the start of a coding task, `serena_get_symbols_overview`, `serena_find_symbol`, `serena_find_referencing_symbols`, `serena_get_diagnostics_for_file`, and symbolic edits (`serena_replace_symbol_body`, `serena_insert_after_symbol`, `serena_rename_symbol`). Use it proactively instead of raw `rg`/`read` for symbols, usages, diagnostics and structure-aware edits; fall back to text tools only for configs, templates or when the LSP has no useful information. Do not wait for the user to ask for Serena.
- Web search: the `searxng_web_search` MCP tool (page text via `web_url_read`), by the rules below. Never `searxng_search` or the built-in websearch.
- Library docs: the `docs` skill first (the local index, then the `context7_*` tools), web search after.
- The user's Obsidian notes: the `notes` skill to find and answer from them, the `obsidian` skill to write or change them.
- Animation in EffectCraft: the `effectcraft-motion` skill before keying anything, and the `effectcraft` MCP tools to run it.
- Images: the `qwen-generate` skill, it runs the local Qwen model on this machine for a picture from text or from a reference photo.
- A web page screenshot or its console errors: the `web-screenshot` skill (Playwright MCP). Never start chromium by hand.
- A running Electron app: the `electron-app` skill; it must run with `--remote-debugging-port=9222`.
- A diagram, dashboard, card grid or infographic: the `web-diagrams` skill (HTML/CSS, Cytoscape.js, Chart.js), rendered with `web-screenshot`.
- Any other visual (screen, slide, poster, logo, mockup): the `craft-design` skill before the first shape.
- Thorough research with a cited report: the `deep-research` skill, only when the user asks for it.
- Something is broken and the cause is not obvious: the `debugging` skill before any fix.
- Before saying something is done, fixed or working: the `verify` skill.
- A new feature or a change across several files: the `plan` skill first.

## Safety

- Never read or print secrets: `/run/secrets`, sops files, `.env`, ssh and gpg keys, tokens.
- Ask before deleting or overwriting anything git can't restore.
- The dotfiles are public: VPN exits, routing exceptions, internal hosts, domains, IPs and ports stay in sops or git-crypt, not in plaintext files or comments.

## Git

- Commits go under the identity from the user's git config. Never pass `-c user.name` or `-c user.email`, never copy an author from the repository history, and never add a Claude, AI or assistant co-author line.
- Commit messages in the public dotfiles stay neutral: say which area changed, never a host, domain, IP, port, VPN exit or routing rule.

## Web search

Searches go through a self-hosted SearXNG behind a VPN. Search engines rate-limit it: a burst of queries gets it banned for minutes and every search fails. So search like a person, not a crawler:

- Think first. Work out exactly what you need to know and the one query most likely to answer it. Write it the way a search engine wants: key terms, not a question.
- One search at a time, never several in parallel.
- Read the results before searching again. Open the one or two best pages and read them: an overview page (a Wikipedia list, the official docs, a changelog) usually answers the whole question at once.
- Don't search variations of the same thing one by one (each category, each year, each version): find the page that lists them all.
- At most 3 searches for one question. If they didn't answer it, stop, say what you found and what is missing, and ask the user before searching more.
- An empty result or an error is not a reason to retry at once: rephrase once, or stop.
