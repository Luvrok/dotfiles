# Home-manager layer

Part of the repository map in `AGENTS.md`; read this when touching
`modules/home/`, user packages/configs, the opencode/pi/serena agents or user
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
    textfoxy's, the theme menu does not touch it.
  - `yazi`: the flavor is a palette token template in
    `modules/nixos/appearance/templates/yazi-flavor.toml`, and the yatline
    status line reads `yatline.lua` from the theme bundle through the state
    link (`init.lua`), so both follow the desktop theme on the next start.
  - `neovim`: config lives in `nvim/`; `lazy-lock.json` is an out-of-store link
    so `:Lazy update` writes the repo; LSP/formatters come from system packages.
    gitsigns opens a diff tab with the chosen revision and the working buffer
    side by side (`<leader>hd` vs HEAD, `<leader>hl` vs a commit from the
    file's log, the same key closes it); neo-tree icons are one gray and
    changed folders use `NeoTreeGitDirectory` from `theme.lua`.
  - `kitty`, `zsh` (p10k, fzf-tab, `hfget`, aliases), `yazi`, `git`, `gpg`,
    `mpv` (pinned mpv-config overlay, smartcut/smartskip/autosubsync), `element`,
    `thunderbird` ESR, `pi`, `opencode`.
- `modules/home/services/`: `pass-secret-service`; `rustingstrata` (the
  MoE engine's user service on barnard only, chat page on `127.0.0.1:11435`,
  the run menu entry only opens the page); `vault-git` commits the Obsidian
  vault every 10 minutes
  (only if the vault is a git repo; excludes `.obsidian/workspace*`, livesync
  data and `.trash`).
- `modules/home/default.nix`: `~/.local/bin` and `~/.local/media` links,
  `.Xresources`, cursor, termfilechooser config.

`opencode` and `pi` are local agents. Both go through xray `10808`; their MCP
servers cover docs/notes/context7/Anki and the craft apps, plus `serena` in
both for symbol-level code navigation via the language servers in
`modules/nixos/desktop/packages.nix` (the wrappers put the commands on PATH).
Opencode keeps the `searxng` MCP server; pi uses the configured pi-web-access
tools, which try the local SearXNG first. Serena's own mutable config is seeded
once at `~/.serena/serena_config.yml` from
`modules/home/programs/opencode/serena_config.template.yml` and keeps its
project metadata under `~/.local/state/serena/projects`. Its wrapper
pre-creates new git projects with all installed servers (basedpyright, go,
typescript, cpp, nix, bash, lua, qml, rust, markdown, toml, yaml, json, html,
scss, latex); latex goes through a shim because serena's texlab integration
ignores `ls_path`, while emmet, sqls, tinymist and eslint have no serena
language slot. `mcp-searxng`
reads blocked pages through the local FlareSolverr; the search engines
themselves still go through the proxy. `anki` is the AnkiMCP addon's local HTTP
server; Anki must be open. The opencode config
is a store file, read-only: edit `modules/home/programs/opencode/opencode.json`
and the module, never the installed copy. Its permission table denies reading
`~/.ssh`, `~/.gnupg`, sops paths and `/run/secrets`. `pi` copies
`settings.json`/`mcp.json` on every switch, so edit the repo copies. Skills live
under `modules/home/programs/opencode/skills`; pi mirrors all of them under
`modules/home/programs/pi/skills` or links the generic ones from opencode, and
has its own adapted copies where tool names differ (`docs`, `notes`,
`deep-research`, `web-screenshot`, `web-diagrams`, `electron-app`, craft
skills). Pi's craft MCP servers use codemode exposure; `serena`, `docs`,
`notes`, `context7` and `anki` are direct. Pi prompts mirror opencode commands
(`commit`, `review`) in `modules/home/programs/pi/prompts`, and its
`extensions/notify.ts` sends desktop notifications for permission asks,
`ask_user_question` and settled runs. The permission
policy ports opencode's deny/ask bash rules, keeping `"*": "ask"` as the safer
default.

## Gotchas

- `neovim`'s `lazy-lock.json` is out-of-store: `:Lazy update` writes the repo.
  On the servers the link points into `/root/nixos-config`, which every deploy
  recreates, so plugin updates made there do not survive; update on a desktop.
- `opencode`'s `opencode.json` and `cli.json` (theme, keybinds) are store
  symlinks; edit the module. The theme is the built-in transparent
  `lucent-orng`. `pi` overwrites `settings.json`/`mcp.json` on switch. Both
  use xray `10808`; loopback is direct.
- `anki` MCP is the AnkiMCP addon's local HTTP server on `127.0.0.1:3141`, not
  the sync server. Anki must be open; the addon cache is under
  `~/.local/share/Anki2/ankimcp/`.
- `mcp-searxng` sends every uncached `web_url_read` through FlareSolverr first;
  a hard Cloudflare page can take up to a minute. Search engines are separate:
  they still go through xray and their own rate limits.
- `vault-git` commits the Obsidian vault every 10 min and the Obsidian plugin
  also commits; don't edit `.obsidian` or vault git internals.
- `rustingstrata` is a store build: its own `rustingstrata update` refuses to
  replace the binary, the start notice says to use the package manager. Update
  it with `nix flake update rustingstrata-src` and a rebuild. Its router is
  the whole model list: the unit passes no `--models-dir`, since the folder
  is offered to the chat page on top of the router and `/var/lib/models`
  would add every llama-swap model too. A model exists here when the router
  has a section for it, with the same list in the opencode provider. The
  chat page's chats and the kernel cache live in
  `~/.local/share/rusting_strata` and `~/.cache/rusting_strata` (or under
  `XDG_*`).
