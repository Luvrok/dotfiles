# Home-manager layer

Part of the repository map in `AGENTS.md`; read this when touching
`modules/home/`, user packages/configs, the opencode/pi agents or user
services.

`modules/home/` is imported whole for barnard and dash (`make_hm`). The
servers get root's home from `modules/home/server.nix` (`hm_root` in
`flake.nix`): the same `programs/zsh`, `programs/neovim` and `programs/git`,
with `local.desktop.enable` off and `local.repoDir = "/root/nixos-config"`.
`modules/home/options.nix` is the only host-specific switch; the neovim module
writes `lua/host.lua` from `local.repoDir`, so no lua file hardcodes a path.

- `modules/home/local/sh/`: `snix` plus wrappers `sapply`, `sboot`, `supdate`,
  `sclean`; `vm` (QEMU launcher); `qwen-batch` (Qwen image batch);
  `volume`, `brightness`, `webcam`, `shell-proxy`, `vnstat` (defaults to
  summing the physical interfaces in the db, wlan0 and enp14s0, so wifi and
  ethernet history stays in one view; vnstat's own pick is the busiest one).
  `modules/home/local/media/`
  holds the sound effects and the neofetch image.
- `modules/home/programs/`:
  - `librewolf` + `firefox` via textfoxy: profiles `life`/`work`, policies,
    privacy prefs, local DoH, containers, app-window, container toggle,
    mpv-pip, rofi tabs, unload-pinned; `librewolf-app`. the font family and
    the css colors come from `appearance`; the browser theme itself is
    textfoxy's.
  - `yazi`: the flavor comes from the theme bundle
    (`modules/nixos/appearance/templates/yazi-flavor.toml`), the yatline
    colors live in `init.lua`, both the fixed gruvbox-dark look.
  - `neovim`: config lives in `nvim/`; `lazy-lock.json` is an out-of-store link
    so `:Lazy update` writes the repo; LSP/formatters come from system packages.
    gitsigns opens a diff tab with the chosen revision and the working buffer
    side by side (`<leader>hd` vs HEAD, `<leader>hl` vs a commit from the
    file's log, the same key closes it); neo-tree icons are one gray and
    changed folders use `NeoTreeGitDirectory` from `gruvbox.lua`.
  - `kitty`, `zsh` (p10k, fzf-tab, `hfget`, aliases), `yazi`, `git`, `gpg`,
    `gopass` (the existing pass store in `~/.password-store` in place, no
    automatic git sync), `mpv` (pinned mpv-config overlay,
    smartcut/smartskip/autosubsync), `element`, `thunderbird` ESR, `pi`,
    `opencode`.
- `modules/home/services/`: `gopass-secret-service` (D-Bus Secret Service
  daemon backed by gopass; `local/sh/gopass-import-secret-service` converts
  old `pass-secret-service` entries); `ccusage-dashboard` (the
  token-usage dashboard for opencode/pi on `127.0.0.1:11436`, barnard only,
  from the project's home-manager module; reads the user's agent data);
  `vault-git` commits the Obsidian vault every 10 minutes
  (only if the vault is a git repo; excludes `.obsidian/workspace*`, livesync
  data and `.trash`).
- `modules/home/default.nix`: `~/.local/bin` and `~/.local/media` links,
  `.Xresources`, cursor, termfilechooser config.

`opencode` and `pi` are local agents. Both go through xray `10808`; their MCP
servers cover docs/notes/context7/Anki/nixos and the craft apps. `mcp-nixos`
(from `pkgs.mcp-nixos`, on both wrapper PATHs) queries nixpkgs packages,
NixOS/Home Manager/darwin options, flakes, channels, binary cache and Nix docs
through the live APIs; opencode exposes its tools directly under `nixos`
(`codemode: false`), pi uses direct `exposure`. Their global `AGENTS.md` rules
require using it for Nix lookups and option/package verification. Opencode
keeps the `searxng` MCP server; pi uses the configured pi-web-access tools,
which try the local SearXNG first. `mcp-searxng` reads blocked pages through
the local FlareSolverr; the search engines themselves still go through the
proxy. `anki` is the AnkiMCP addon's local HTTP server; Anki must be open.
Both agents' global `AGENTS.md` carry an early "Library docs — check first"
section requiring the `docs` MCP's `list_libraries` as the first call on any
library/tool/API task (before memory, code written from memory, context7 or
web search) and `search_docs` for a library it lists, with call-context7-first
advice explicitly overridden; the `docs` skill's description is a routing aid
for the same check, the AGENTS section is the main trigger. The live index
(including hand-added libraries) is the source of truth; the
declarative list stays in `modules/nixos/docs-mcp/sources.nix`. The opencode
config is a store file, read-only: edit
`modules/home/programs/opencode/opencode.json` and the module, never the
installed copy. Its permission table gates secret paths (`~/.ssh`, `~/.gnupg`,
sops paths, `/run/secrets`, `~/.password-store`, the repo `secrets/`) behind
ask on read, edit and bash — in the bash tables the secret asks sit after the
read-only-command allows and before the destructive denies, so a plain
`cat ~/.ssh/...` asks while `rm -rf ~/.ssh/...` still denies; pi gates the
same paths. External
paths are denied except the allow list
(`/tmp/opencode/**`, the desktop browser capture directory
`/tmp/opencode-browser-client-*/**`, and `~/.cache/opencode/**` for browser
exports). `pi` copies `settings.json`/`mcp.json` on every switch, so edit the
repo copies. Its pinned npm packages in `settings.json`
include `pi-context-view@0.10.0` (`/context usage`, `/context injections`,
`/context config`; optional config at
`~/.pi/agent/extensions/pi-context-view.json`; adds nothing to model context).
Skills live under `modules/home/programs/opencode/skills`; pi links most of
them straight from there and keeps its own adapted copies only where tool
availability or behaviour really differs (`deep-research` web modes,
`effectcraft-motion` codemode snippets, `electron-app`/`web-screenshot`
tool subsets, `news` scratch path). Skills that serve both harnesses use
the MCP servers' own tool names; each harness's AGENTS.md carries its
prefix convention. For a missing docs library the agent only proposes
name + URL to the user in chat — it cannot queue or scrape anything (the
queue tree is root-only and its units are not auto-enabled, see
`docs/nixos.md`); adding a library is the user's manual decision.
`fetch_url` is enabled on the docs and notes servers in both harnesses. TODO (future): a per-project generated docs inventory — only the
libraries a project actually uses, with descriptions, generated from
`sources.nix` and the queue records rather than maintained by hand (the
aitvann/skills model); the global server instructions with descriptions are
the interim step. Pi's craft MCP servers use codemode exposure; `nixos`, `docs`,
`notes`, `context7` and `anki` are direct. Pi prompts mirror opencode commands
(`commit`, `review`) in `modules/home/programs/pi/prompts`, and its
`extensions/notify.ts` sends desktop notifications for permission asks,
`ask_user_question` and settled runs. The permission policy ports opencode's
deny/ask bash rules, keeping `"*": "ask"` as the safer default.

## Gotchas

- `neovim`'s `lazy-lock.json` is out-of-store: `:Lazy update` writes the repo.
  On the servers the link points into `/root/nixos-config`, which every deploy
  recreates, so plugin updates made there do not survive; update on a desktop.
- `opencode`'s `opencode.json` and `cli.json` (theme, keybinds) are store
  symlinks; edit the module. The theme is the built-in transparent
  `lucent-orng`. `pi` overwrites `settings.json`/`mcp.json` on switch, and
  installs missing configured npm packages into `~/.pi/agent/npm` on start
  (pinned versions in `settings.json`). Both use xray `10808`; loopback is
  direct.
- `anki` MCP is the AnkiMCP addon's local HTTP server on `127.0.0.1:3141`, not
  the sync server. Anki must be open; the addon cache is under
  `~/.local/share/Anki2/ankimcp/`.
- `mcp-searxng` sends every uncached `web_url_read` through FlareSolverr first;
  a hard Cloudflare page can take up to a minute. Search engines are separate:
  they still go through xray and their own rate limits.
- `vault-git` commits the Obsidian vault every 10 min and the Obsidian plugin
  also commits; don't edit `.obsidian` or vault git internals.
- `gopass` keeps the pass store at `~/.password-store` in place, with
  autosync/autopush off; its `secret-service/` entries are not compatible with
  `pass-secret-service`'s `secret_service/`. Stop both daemons, run
  `gopass-import-secret-service`, then start `gopass-secret-service`. The
  flake patches gopass 1.17.4 to accept libsecret/GnuTLS's 129-byte DH public
  value.
- opencode's bash rules glob-match the scanner-produced top-level command
  string(s): a destructive command nested inside `bash -c ...`,
  `python3 -c ...`, a command substitution or a redirect target is not a
  separate top-level command, so the `rm`/`find` deny patterns do not match
  it, and opencode bash defaults to allow, unlike pi's ask default. Accepted
  limitation, noted 2026-12-28; secret-path asks sit before the destructive
  denies so combined commands still deny. Revisit if a destructive nested
  command ever slips through.
- opencode's `grep`/`glob` tools are not path-gated: in the V2 permission
  model the grep resource is the regex and the glob resource is the pattern,
  not the search path, so the read/edit secret rules do not cover them. For
  searches touching secret-adjacent paths use bash `rg` (ask-gated by the
  bash patterns) instead of the grep tool.
