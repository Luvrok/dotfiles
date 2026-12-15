# Global rules

- Reply in the language of the user's message, usually Russian. Code, comments and commit messages stay in English.
- Be brief and direct: no intro, no praise, no summary of what you are about to do. Say plainly when you don't know something or when a step failed.
- Don't make up flags, options, APIs or facts. Check them in the docs, the code or with a search first.

## Code work

- Serena first for exploring and changing code: it has LSP-backed views of the repo (qml, nix, lua, python, go, bash, etc.). At the start of a coding task call `serena_initial_instructions` once, then `serena_get_symbols_overview` or `serena_find_symbol` for the source files involved. It gives exact symbols and bodies, `serena_find_referencing_symbols` for usages, `serena_get_diagnostics_for_file` for errors, and symbolic edits (`serena_replace_symbol_body`, `serena_insert_after_symbol`, `serena_rename_symbol`, `serena_replace_in_files`) that keep structure intact. Source includes `.nix`, `.qml`, `.lua`, `.py`, `.go`, `.ts`, `.js`, `.sh` and the like. Serena's LSP does not cover every file or always parse a tree; when it errors, returns nothing useful or cannot handle a file type, fall back to `read`/`grep`/`rg`/`glob`. Non-code configs, templates and docs can use native tools directly. The `serena-gate` plugin repeats this rule in the request and on the native tool descriptions. Do not wait for the user to ask for Serena.

## The machine

- It runs NixOS. There is no apt or pacman, `pip install` and `npm -g` don't work. Run a missing program with `nix shell nixpkgs#<package> -c <command>`.
- The system and home config is a flake in `~/HOME/infra/dotfiles`. Files in `/etc` and links into `/nix/store` are read-only, change the flake instead.
- Don't run `nixos-rebuild`, `nix flake update` or `sudo`. Tell the user what to run.

## Tools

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
