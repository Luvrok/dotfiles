# Dotfiles

> **AI: read this file before changing anything here.** It is the map of the
> repository. General agent rules (language, tools, safety, git) live in
> `modules/home/programs/opencode/AGENTS.md`, installed as
> `~/.config/opencode/AGENTS.md`; this file adds the repo-specific map and
> invariants. Read the relevant host/module file as well, not the map alone.
>
> **Code tools:** the `serena` MCP server (LSP) is the best first tool for
> exploring and editing code — overview, symbols, references, diagnostics,
> symbolic edits; it understands the repo, so start code work with it.
> `rg`/`read` stay available and are fine whenever they fit better or Serena
> has no useful answer. The full rule is in
> `modules/home/programs/opencode/AGENTS.md`.
>
> **Keep this file current.** When a change alters a host, service, port,
> module layout, secret file, deploy path or xray config, update this
> `AGENTS.md` in the same commit. If code and this file disagree, the code is
> right: fix this file. Never invent facts to fill a gap; point to the file or
> say it is unknown.
>
> Last full review: 2026-12-15. Deployed hosts may be older than the repo;
> check the live unit (`systemctl`, `journalctl`, `ss`, `curl`) before saying a
> change is live. The repo is public: no secret values, addresses, client
> names, tokens or private domains belong in this file.

## 1. What this repo is

A NixOS flake for five machines, plus a home-manager environment for the two
desktops. It owns the whole system: boot, disks, networking, DNS, VPN exits,
nginx sites, media services, the Hyprland/Quickshell desktop, browser profiles,
the local AI stack and the OpenCode/pi agent configuration.

```
flake.nix                  hosts, pins, overlays, home-manager wiring
hosts/<host>/              per-host NixOS config, hardware, disks, services
modules/nixos/             shared NixOS modules (all hosts)
modules/nixos/desktop/     desktop-only modules (barnard, dash)
modules/home/              home-manager modules (barnard, dash)
secrets/                   sops files and git-crypt material
```

`README.md` is the short human entry point; this file is the detailed map.
`nixos/` has no active modules.

## 2. Hosts

| host | role | platform | secrets | deploy |
|---|---|---|---|---|
| `barnard` | main desktop, AMD GPU, Hyprland/Quickshell, AI stack, Kodi, xray client | x86_64, `amdgpu`, kernel 7.2 | `secrets/barnard.yaml` (default), `secrets/barnard-xray.yaml`, optional `secrets/arr.yaml` | local: `sapply` / `snix switch` |
| `dash` | second desktop, NVIDIA + Intel hybrid, Hyprland, zapret | x86_64, NVIDIA PRIME | none (no sops-nix in its output) | local: `sapply` / `snix switch` |
| `kessel` | US VPS: xray VPN exit, camouflage nginx, subscription, traffic accounting | 10 GB VPS, disko LVM, small disk | `secrets/kessel.yaml` (default) | remote: `sapply kessel kessel` |
| `mos-eisley` | FI VPS: xray VPN exit, public nginx/TLS sites, xray tunnel to jedha, subscription, traffic | 2 GB VPS, disko LVM, small disk | `secrets/mos-eisley.yaml` (default) | remote: `sapply mos-eisley mos-eisley` |
| `jedha` | home media/server: music, books, torrents, bots, translation, xray client | home LAN, disko, iwd/networkd | `secrets/barnard.yaml` (default) + explicit `secrets/jedha.yaml` for xray | remote on LAN: `sapply jedha jedha` |

Real addresses are in git-crypt: `hosts/*/address.nix`, `hosts/jedha/network.nix`
and `modules/nixos/desktop/private-hosts.nix`. Do not copy them into plaintext.
The desktop `/etc/hosts` names come from the last file, so `ssh root@kessel`,
`root@mos-eisley` and `root@jedha` work from barnard/dash.

`kessel` is a server only: xray, nginx camouflage, subscription/traffic, no
user services. `mos-eisley` is the public web edge: nginx TLS vhosts, ACME,
xray, and localhost tunnel inbounds that reach jedha. `jedha` runs the actual
media/services and reaches the internet through xray to mos-eisley.

## 3. Flake, pins and overlays

`flake.nix` is the only entry point. Important pins:

- `nixpkgs` (`nixos-unstable`) — the system and most packages.
- `nixpkgs-hypr` — a **fixed rev** for Hyprland, Quickshell and their mesa/portal.
  Do not bump casually; the comment says: bump, rebuild, test the session, roll
  back if worse. `nix flake update` leaves a rev alone.
- `xray` — its own nixpkgs input; `pkgs.xray` is overlaid from it. Bump with
  `nix flake update xray`; the server and `xray-traffic`/`xray-subscription`
  must move together.
- `nixpkgs-llama-cpp`, `llama-src`, `nixpkgs-sd` — the local AI stack. llama.cpp
  is built from `llama-src` with the llama snapshot's dependencies; ROCm targets
  only `gfx1101`; Vulkan is the other build. `llama-swap` follows the same snapshot.
- `rustingstrata-src` — RustingStrata, the pure-Rust engine for MoE models that
  do not fit in VRAM. Upstream has no flake, so the source is a `flake = false`
  input and `modules/nixos/desktop/rustingstrata.nix` builds it from the
  source's own `Cargo.lock` (no cargo hash to bump). Bump with
  `nix flake update rustingstrata-src`.
- `opencode` — a separate nixpkgs snapshot for `opencode` and
  `opencode-desktop`, overlaid as `pkgs.opencode*`. Bump the agent zone with
  `nix flake update opencode serena`, or opencode alone with
  `nix flake update opencode`.
- `serena` — the LSP-backed MCP server (`oraios/serena`), built from upstream's
  uv2nix flake against this nixpkgs; overlaid as `pkgs.serena`. Bump with
  `nix flake update serena` (or together with opencode, see above).
- `home-manager`, `disko`, `sops-nix`, `zapret-discord-youtube`, `textfoxy`,
  `voidsddm`, `lazygit`, `kodi`, `dispatch` (off), `chair-rental-bot`.

The `pkgs` overlay adds the StoryTold craft AppImages (`photocraft` …
`filmcraft`), `xray`, `opencode`, `opencode-desktop`, `serena`,
`llama-cpp-vulkan`, `llama-cpp-rocm`, `llama-swap`, `rustingstrata`, and
`stable-diffusion-cpp` (Vulkan). `pkgs-hypr` is a separate
import with the quickshell peak-mono patch. `make_hm <user>` wires home-manager
with the same `pkgs` and passes `inputs`, `system`, `videoDrivers`, `fontSize`.

Outputs: `nixosConfigurations.{barnard,dash,kessel,mos-eisley,jedha}`,
`packages.{llama-cpp-rocm,llama-cpp-vulkan,rustingstrata}`, and
`apps.update-craft-apps` (`nix run .#update-craft-apps` updates the AppImage
versions/hashes in `modules/nixos/desktop/craft-apps.nix`).

Do not run `nix flake update`, `nixos-rebuild`, `nh` or `sudo` yourself. Tell
the user the command.

## 4. NixOS layer

`modules/nixos/default.nix` is imported by every host. It only imports modules
that are off until a host enables them:

- `doh` + `doh/local-doh` — dnscrypt-proxy on `127.0.0.1:5053` over DoH,
  systemd-resolved pointed at it, local DoH endpoint `127.0.0.1:3053` for
  browsers; see `modules/nixos/doh/`.
- `small-disk` — weekly GC, store optimise, 3 generations, no docs; for the VPS.
- `kiss-worker` — KISS-Translator sync server; state in `/var/lib/kiss-worker`.
- `xray-geodata` — provides `geoip.dat`/`geosite.dat` to `services.xray` via
  `XRAY_LOCATION_ASSET`.
- `xray-traffic` — per-user traffic sampler/CLI; see §7.
- `xray-subscription` — per-user subscription renderer; see §7.

`modules/nixos/desktop/` is imported only by barnard and dash. It adds the
desktop options (`videoDrivers`, `fontSize`), locale/timezone, desktop users and
groups, sudo policy, SDDM, PipeWire, fonts, GTK/Qt themes, XDG/MIME/portals,
QMK, udevil, libvirt, Syncthing, RGB-off, the Hyprland session and the AI/MCP
stack. Hosts turn features on with `dotfiles.*`.

`modules/nixos/appearance/` owns the look: `dotfiles.appearance.font.family`
and `dotfiles.appearance.theme` (a name from `themes.nix`: gruvbox, kanagawa,
tokyo night and cursor, each in dark and light). A palette is tokens with a
job, and the header of `themes.nix` states the contrast each one has to keep
(text 4.5:1, the accent 3:1 against its background, `selFg` only ever text on
`sel`; gruvbox-dark keeps its cream on the orange below the ratio, by choice).
`mkTheme` builds one bundle per theme — gtk css, qt6ct
conf/colors/qss, kitty colors, zathura, x resources, the yazi flavor and the
quickshell palette, with `@bg@`-style tokens filled by
`builtins.replaceStrings` — and home-manager activation links the configured
one to `~/.local/state/hypr-theme`. Every app config points at that link, so
`theme = "kanagawa"` plus a rebuild moves the whole desktop.
`theme-apply <name>` does the same at runtime (see §5); the mode also sets the
portal `color-scheme` and the icon theme, hyprland's borders and empty-desktop
color, and the gtk and qt themes read their colours from the bundle's own
files, not from dconf. `dotfiles.appearance.fonts` is the list the font menu
offers next to `font.family`; `font-apply` switches kitty, the menus, the x
resources and the gtk font live. `look-apply` writes
`~/.cache/hypr-theme/hyprlock.conf` and `~/.cache/hypr-theme/qt6ct.conf` from
the current theme and font state links, so the lock screen and qt apps (on
their next start) follow both picks; `~/.config/qt6ct/qt6ct.conf` links there.
It is exposed as the read-only `dotfiles.appearance.lookApply` package and is
called by `theme-apply`, `font-apply` and home-manager activation through its
absolute store path (the activation service PATH has no
`/run/current-system/sw/bin`).
The bar keeps `dotfiles.appearance.barFont` (OpenMono) whatever the font menu
picks, so its icons and 24 px text look the same in every font. A menu pick is
kept in the state links; the home-manager activation keeps it across boots and
routine switches and replaces it only when the configured default changes (the
`hypr-theme-configured`/`hypr-font-configured` files hold the last default).

The greeter is in `modules/nixos/sddm/theme/` (no longer the `voidsddm` input):
a quickshell-style square card (380 wide, height fits the field, session row
and hints with equal 12 px gaps around the hints; opaque `bg` fill, 1px
border, zero radius, selected wallpaper
`modules/nixos/appearance/wallpaper.jpg` under a
60% black veil, system font, palette tokens, no icons) and
`Main.qml`/`Theme.qml`. It has only the password field (dim `password`
placeholder, square mask `▪`, invisible caret so no bright bar sits over the
placeholder), a clickable session selector (`< <name> >`, no "session" label;
tab/backtab cycles sessions, `sessionModel` gives `name`) and clickable key hints
(`tab session`, `f10 suspend`, `f11 poweroff`, `f12 reboot`). `metadata.desktop` carries
`QtVersion=6` (SDDM 0.21 defaults to Qt5 and falls back to the built-in theme
when the Qt5 greeter is missing), plus `Type=sddm-theme` and `Theme-API=2.0`.
`modules/nixos/sddm.nix` builds it as theme `quickshell`; `display-manager.preStart` makes
three quick udev checks for a real keyboard (0.2 s apart) and starts anyway if none is found
(the boot `usbhid`/`hid_generic` modules are loaded from initrd in
`desktop/boot.nix`), then runs `sddm-look-sync`, which copies the
theme and generates `Theme.qml` from the user's state links into
`/run/sddm-look/themes/quickshell` (`ThemeDir` points there). Every system
switch runs the same sync through `system.activationScripts.sddmLookSync`, so
a new theme package reaches the next greeter without a reboot; a systemd path
unit reruns it when `~/.cache/hypr-theme/theme.json` or
`~/.cache/hypr-font/font.json` changes, so a runtime pick reaches the next
greeter on logout. The lock screen in
`modules/nixos/appearance/templates/hyprlock.conf` uses the same card fill,
border, wallpaper, veil, palette and font with just the 340×34 field centered
in a 380×74 opaque card (no labels or icons); `hypridle` runs it on the cached config.
The greeter and lock screen were audited on 2026-12-15 against SDDM 0.21.0 /
Qt 6.12.0, hyprlock 0.9.7 and Quickshell 0.3.2 and rendered in test-mode and
nested Hyprland; the version-specific details are in §14.

Plymouth is enabled on the desktops via `modules/nixos/desktop/plymouth.nix`:
theme `hud`, a black and white script-plugin loader drawn by
`plymouth/generate.py` and animated in `plymouth/hud.script` (two
counter-rotating HUD rings and a pulsing reticle).

The desktop network is in `modules/nixos/desktop/network.nix`: systemd-networkd
plus iwd, the wired `enp14s0` with DHCP and route metric 100, `wlan0` with 600,
and only one link live. `network-link-boot` decides once at boot by the cable's
carrier (cable: wire up, radio powered off; no cable: radio on, wire down); the
wi-fi menu (`mod+ctrl+w`) switches at runtime through `scripts/wired` and sudo
in the askpass: the ethernet row takes the cable and powers the radio off, a
network joins wifi and takes the cable down, and the menu wakes the radio for
its list and puts it back to sleep when the cable keeps the link. The ethernet
row stays while the cable is in, even with the link down: the carrier is read
through ethtool then, since sysfs answers EINVAL on a down link. Power save is
set off again whenever the radio is woken. No daemon watches the links. The
metric still orders them, and
`arp_ignore=1`/`arp_announce=2` keep the wired address on the wired mac (same
subnet; without them inbound goes to whichever nic answered arp last).
`wifi-powersave-off` turns the 802.11 power save off after iwd, and the boot
unit and `scripts/wifi` set it again whenever the radio wakes (the menu's
`iw` call is one no-password sudo rule).

`modules/nixos/hyprland/` is the session: Hyprland + Quickshell from
`pkgs-hypr`, config in `/etc/xdg/hypr` and `/etc/xdg/quickshell/hyprland`,
QML shell/menus/widgets in `quickshell/`, helper scripts in
`quickshell/scripts/`, keybind pages in `keys.conf`. `hyprland.lua` starts the
shell, lock and idle. `Features.qml` is generated at build time (jarvis off) and
`keys.conf` has jarvis's line removed. The desktop has `hypr-askpass`,
`hypr-dmenu`, `hypr-pinentry`, `wall-*`, screenshot/record and the
`proxychains-xray` config. The desktop overlay pins `mpv-config` (and
`lazygit`, currently off until the flake's go catches up) and adds the
`ssh`/`ocr` wrappers from `desktop/overlays`.

Other shared modules:

- `llama-swap` — local OpenAI-compatible gateway on `127.0.0.1:11434`, config
  validated at build time from `config.yaml`; models/aliases/contexts live
  there. ROCm/Vulkan choice and the iGPU hiding are in `default.nix`.
- `llama-swap/searxng.nix` — SearXNG on `127.0.0.1:11433`, outgoing through
  xray `10808`; the agent web search tool. DuckDuckGo and Wikidata are removed:
  both answer with a captcha or 403 through the proxy.
- `docs-mcp` — docs index container, MCP on `127.0.0.1:6280`, embeddings from
  llama-swap, sources in `sources.nix`. Read-only for agents; refreshed by
  hand from the bar.
- `notes-mcp` — the Obsidian vault in its own container, MCP on
  `127.0.0.1:6281`; libraries `notes`, `self`, `wiki`. Refreshed by hand from
  the bar. A note just written is read by path, not search.
- `mcp-update` — the bar's two manual index updates: a check timer marks a
  button orange, a click refreshes notes/docs on the GPU
  (`llama-embed-gpu` on `127.0.0.1:5801`, while llama-swap is paused).
- `opencode-keys` — reads `secrets/opencode.json` and creates per-provider sops
  secrets; no keys in the store.
- `jedha-tunnel` — desktop SSH tunnel to jedha (host in git-crypt): exposes
  media/service ports and sshfs mounts `/media/jedha-*`. Imported by
  `desktop/services.nix`, so it is active on barnard/dash.
- `pipewire` — 96 kHz graph, DeepFilter noise source, USB sink priorities.
- `qmk` — QMK/VIA/Vial and the keymap YAMLs; `gtk`, `qt`, `fonts`, `sddm`,
  `plymouth`, `udevil`, `xdg`, `virtualisation`, `syncthing`, `rgb-off`,
  `wine-gaming`, `roblox` (off by default), `kiss-worker`.

Host-specific pieces:

- `hosts/barnard`: AMD, Hyprland, docs/notes MCP, opencode keys, wine games,
  Roblox off, Kodi with `arr` secrets and subtitle translators, SDDM/Weston
  greeter (theme in `modules/nixos/sddm/theme/`, weston.kiosk command in the
  host file), xray client in `hosts/barnard/xray.nix`.
- `hosts/dash`: NVIDIA/Intel desktop, Hyprland, zapret; no sops/xray.
- `hosts/kessel`: disko, network, camouflage nginx, xray server/subscription/
  traffic, package set, small-disk.
- `hosts/mos-eisley`: disko, network, nginx + ACME + stream, xray server,
  subscription/traffic, small-disk.
- `hosts/jedha`: media/services, docker, network, xray client, sops, no nginx.
  LibreTranslate is pinned to a frozen nixpkgs and locally patched for batch
  speed; see `hosts/jedha/libretranslate`.

## 5. Home-manager layer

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
servers are docs/notes/context7/SearXNG/Anki and the craft apps, plus `serena`
in opencode for symbol-level code navigation via the language servers in
`modules/nixos/desktop/packages.nix` (the opencode wrapper puts them on PATH).
Serena's own mutable config is seeded once at `~/.serena/serena_config.yml`
from `modules/home/programs/opencode/serena_config.template.yml` and keeps its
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
under `modules/home/programs/opencode/skills`; pi mirrors a subset under
`modules/home/programs/pi/skills`.

## 6. Secrets and encryption

Two layers:

- **sops** for YAML/JSON values; decrypted by sops-nix at activation to
  `/run/secrets`. Barnard uses a generated age key at
  `/var/lib/sops-nix/key.txt`; kessel, mos-eisley and jedha derive the age
  identity from `/etc/ssh/ssh_host_ed25519_key`.
- **git-crypt** for files whose plaintext must not be in git; the working tree
  is plaintext, the blob is encrypted. Check with `git-crypt status`.

`.sops.yaml` recipients: barnard, jedha, kessel, mos-eisley (all age; the VPS
keys are derived from `/etc/ssh/ssh_host_ed25519_key`). Creation rules are by
path. `.gitattributes` marks the git-crypt files:
`hosts/{kessel,mos-eisley}/address.nix`, `hosts/kessel/camouflage-domain.nix`,
`hosts/mos-eisley/install/*`, `hosts/jedha/network.nix`,
`modules/nixos/jedha-tunnel.nix`, `modules/nixos/desktop/private-hosts.nix`,
`secrets/**`.

| file | used by | contents |
|---|---|---|
| `secrets/barnard.yaml` | barnard default; jedha default | app/service secrets (media, bots, MCP, etc.) |
| `secrets/barnard-xray.yaml` | barnard xray | full client configs for the `kessel` and `finland` profiles |
| `secrets/jedha.yaml` | jedha xray, explicit `sopsFile` | jedha client xray config |
| `secrets/kessel.yaml` | kessel | xray server config, camouflage nginx config, subscription params |
| `secrets/mos-eisley.yaml` | mos-eisley | xray server config, subscription params, htpasswords |
| `secrets/arr.yaml` | barnard Kodi | optional *arr credentials; missing file only warns |
| `secrets/opencode.json` | barnard opencode | provider API keys; names only, no values here |

Rules:

- Never print, copy or commit a secret. Use `sops -d` into a `0600` temp file,
  modify, `sops set --value-file`, then delete the temp. Verify the value type
  and a normalized roundtrip; hash/compare the other keys to prove they did not
  change.
- A new sops file needs a creation rule in `.sops.yaml` and a `sops.secrets`
  entry with `sopsFile`/`key` (see `hosts/jedha/default.nix` for an explicit
  host-specific `sopsFile`; the default remains `secrets/barnard.yaml` for the
  other jedha secrets).
- A secret that must restart a unit gets `restartUnits`; a oneshot that should
  regenerate on change needs a timer or another trigger, not `restartUnits`.
- Do not put secrets in comments, commit messages or `AGENTS.md`. The repo is
  public: no new addresses, domains, SNI, client names, tokens or keys in
  plaintext.
- Host addresses and the camouflage/SNI domain are git-crypt; the public web
  vhosts are in `hosts/mos-eisley/nginx/http.conf`.

## 7. Xray / VPN stack

All server/client configs are **sops**, not plain files: kessel/mos `xray.config`,
jedha `xray.config` in its own file, barnard profiles in `barnard-xray.yaml`.
There is no `hosts/*/xray.json` for kessel/mos/jedha.

### Servers

Both VPS run `services.xray` with `DynamicUser`, credentials via
`LoadCredential`, `MemoryMax=512M`, `Restart=always`, state in `/run/xray`.

- Inbound `xhttp-in`: VLESS + REALITY + xhttp, listens `127.0.0.1:10443`.
  The public listener is nginx stream on `443`.
- nginx stream reads SNI: the REALITY SNI goes to xray `10443`; every other SNI
  goes to the local TLS vhosts on `127.0.0.1:8443`. Unknown SNI goes to web, not
  xray: sending it to xray makes REALITY close the handshake, which is an
  active-probe fingerprint.
- REALITY target is the local nginx TLS vhost on `127.0.0.1:8443`; `serverNames`,
  the cert SAN, the nginx `server_name` and DNS must all match.
- Stats API on `127.0.0.1:10085`; `xray-traffic` samples it.
- Kessel has the camouflage site and `/s/` subscription files on the camo
  vhost. Mos-eisley has the public service vhosts on `:8443` and `/s/` on the
  landing vhost; its `in-*` tunnel inbounds on localhost forward to jedha via
  the `portal` route.

### Routing and security invariants

On `xhttp-in` (not on the jedha tunnel inbounds):

- DNS (port 53) goes to `dns-out` (`127.0.0.1:5053`, dnscrypt).
- Private/loopback/link-local/cloud-metadata destinations are blocked:
  `geoip:private`, `0.0.0.0/8`, `10/8`, `100.64/10`, `127/8`, `169.254/16`,
  `172.16/12`, `192.0.0.0/24`, `192.168/16`, `198.18/15`, `::1/128`,
  `fc00::/7`, `fe80::/10`. This stops a VPN client reaching the xray API, the
  local nginx, dnscrypt, the jedha tunnel ports or cloud metadata.
- RU is blocked by `geosite:category-ru`, `domain:ru` and `geoip:ru`; the
  user's own domains are direct before the block, including their subdomains.
  The actual domains are in the host's sops xray config, the public nginx
  config and the git-crypt camouflage file; do not repeat them here.
- `routing.domainStrategy = IPIfNonMatch`; the direct outbound uses
  `streamSettings.sockopt.domainStrategy = ForceIPv4` so IPv6 does not leak.
  `dns.queryStrategy = UseIPv4`.
- Keep `sniffing.routeOnly` and `log.maskAddress`; keep the API local.
- The old `freedom.domainStrategy` is deprecated; use `sockopt`. The old
  `nonIPQuery` still warns and is not fixed yet.

### Clients

- Barnard: `hosts/barnard/xray.nix` has two conflicting services,
  `xray-kessel` and `xray-finland`, each loading a full config from
  `secrets/barnard-xray.yaml`. The selected profile is in
  `/var/lib/xray/profile` (default `kessel`). Switch with
  `systemctl start xray-profile@finland` (polkit allows barnard; no sudo);
  the unit stops both and starts the chosen one. The mixed proxy is
  `127.0.0.1:10808`; `xray-selected-restart` restarts the selected profile when
  its secret changes.
- Jedha: `services.xray` loads `secrets/jedha.yaml`; its local mixed inbound on
  `127.0.0.1:10808` is used by the chair bot, RSSHub, metube and others.
- xray is also the proxy for opencode/pi, Kodi/arr, SearXNG, chair bot,
  metube, RSSHub, `shell-proxy` and the Run menu's xray mode.

### Subscription and traffic

- `xray-subscription` reads the xray config and a params secret (`host`, `port`,
  `publicKey`, `pepper`, optional protocol fallbacks), renders plain and base64
  files per client, and atomically switches a release symlink at
  `/var/lib/xray-subscription`. It validates the inbound, clients, duplicates
  and fields; a bad config leaves the previous links. `/s/` serves it; the
  root-only `index.tsv` in `/var/lib/xray-subscription-admin` maps email to
  token. Tokens are `sha256(email:pepper)[:32]`; a pepper change changes all
  tokens. Timer every 15 min; a deploy does not immediately rerun it.
- `xray-traffic` samples `xray api statsquery -reset=true` every 5 min,
  appends `ts,email,up,down` to `/var/lib/xray-traffic/<YYYY-MM>.tsv`, keeps
  400 days, and exposes `xray-traffic` (`-d`, `-m`, `-u`). The user list is
  dynamic; adding a client needs no code. Missing a run loses that slice; the
  first slice after an xray restart is lost; stored TSV is untouched.
  A `flock` prevents overlapping runs.
- Adding a client: edit the sops `xray.config` clients array, `xray -test` it,
  `sops set`, deploy. Subscription files/tokens and traffic rows follow; no
  changes in these modules. Existing UUIDs, tokens and links must stay
  unchanged; verify hashes.
- SNI/DNS/cert: the SNI must resolve to the same host and match the nginx cert,
  the REALITY `serverNames` and the stream map. The own domains are in `.ru`,
  so `xray -test` warns about GFW blocking; own-domain consistency is a
  deliberate trade-off. Do not change one of SNI/DNS/cert/config without the
  others.

## 8. Services and ports

On the VPS only 22/80/443 are public. Everything else below is loopback or
LAN-only; the firewalls are in §9.

| where | service | port | notes |
|---|---|---|---|
| kessel/mos | nginx stream | 443 | SNI -> xray or web |
| kessel/mos | nginx TLS vhosts | 127.0.0.1:8443 | ACME certs |
| kessel/mos | xray `xhttp-in` | 127.0.0.1:10443 | REALITY/xhttp |
| kessel/mos | xray stats API | 127.0.0.1:10085 | local only |
| kessel/mos | dnscrypt | 127.0.0.1:5053 | DoH |
| mos-eisley | kt-adapter | 127.0.0.1:5391 | kiss-translator Custom spec -> LibreTranslate; `location /kt` on lt.vxrnt.ru |
| desktop | local DoH | 127.0.0.1:3053 | browsers |
| desktop/jedha | xray mixed | 127.0.0.1:10808 | client proxy |
| desktop | llama-swap | 127.0.0.1:11434 | local models |
| barnard | rustingstrata | 127.0.0.1:11435 | MoE engine + chat page, user service |
| desktop | SearXNG | 127.0.0.1:11433 | web search |
| desktop | FlareSolverr | 127.0.0.1:8191 | browser solver for mcp-searxng |
| barnard | docs/notes MCP | 127.0.0.1:6280/6281 | read-only |
| barnard | llama-embed-gpu (manual) | 127.0.0.1:5801 | GPU embed for the bar's index update, not enabled at boot |
| jedha | navidrome | 127.0.0.1:4533 | music |
| jedha | qbittorrent | 8129 | webui; torrent 51413 |
| jedha | anki sync | 127.0.0.1:8130 | |
| jedha | kavita | 127.0.0.1:4545 | books |
| jedha | koito | 127.0.0.1:4110 | listenbrainz |
| jedha | libretranslate | 127.0.0.1:5389 | translation |
| jedha | subtitle-translator | 127.0.0.1:5390 | frontend/backend |
| jedha | metube | 127.0.0.1:8081 | youtube -> inbox -> betanin |
| jedha | betanin | 127.0.0.1:9393 | beets import |
| jedha | kiss-worker | 127.0.0.1:8291 | KISS sync |
| jedha | couchdb | 127.0.0.1:5984 | obsidian livesync |
| jedha | glances | `::`:8208 | LAN monitoring; firewall |
| jedha | syncthing | 22000 tcp, 21027 udp | media sync |
| jedha | rsshub | 127.0.0.1:1200 | off |
| jedha | chair bot | outbound only | telegram via xray |

Mos-eisley nginx vhosts proxy to the same local ports; on mos those ports are
the xray `in-*` tunnel inbounds that reach jedha. The desktop also has an SSH
tunnel/sshfs to jedha (`jedha-tunnel.nix`) for local media and service access.
`hosts/mos-eisley/nginx.nix` has the ACME list; keep it in sync with
`nginx/http.conf` and `nginx/stream.conf`.

## 9. Networking and DNS

- Desktops and jedha use systemd-networkd + iwd; DHCP addresses come from the
  router, but DNS from DHCP/RA is ignored. `dnscrypt-proxy` is the only resolver
  (`127.0.0.1:5053`), with a local DoH endpoint for browsers.
- Kessel/mos use static IPv4 addresses from git-crypt; mos-eisley also has a
  static IPv6 address; IPv6 RA is off on mos; `/etc/gai.conf` prefers IPv4.
- Jedha has static home-LAN addresses in git-crypt (`hosts/jedha/network.nix`);
  ethernet is preferred when both links are up; `wait-online` is off; the
  tunnel waits for the route.
- Desktops get `/etc/hosts` entries for the servers from
  `private-hosts.nix` (git-crypt).
- Firewalls: VPS 22/80/443; jedha 22/22000/42853 plus syncthing UDP; desktop
  22000/51413/61208 and syncthing UDP. Do not open loopback services.

## 10. Conventions and invariants

- Modules are off by default; a host enables them via `dotfiles.*` or
  `services.*`. Shared behavior belongs in `modules/nixos`; host-only behavior
  in `hosts/<host>`.
- Comments are English, lowercase, explain why; no secrets. Nix code is
  formatted with `nixfmt`.
- State lives in `/var/lib/<service>`; use systemd `StateDirectory` or
  `install -d`; secrets live under `/run/secrets` and never in the store.
- Prefer `DynamicUser`, `ProtectSystem`, `ProtectHome`, `PrivateTmp`,
  `NoNewPrivileges`, a small `CapabilityBoundingSet` and `Restart=on-failure`
  for new services, unless the service needs a real user/state.
- `system.activationScripts.copyConfig` copies the repo to `/root/nixos-config`
  on kessel/mos/jedha; `environment.etc."nixos".source = ./.` on all hosts.
- `stateVersion = "26.05"` everywhere; do not bump without a migration.
- The public repo rule: no new addresses, domains, SNI, client names, tokens or
  keys in plaintext. Commit messages stay neutral (area, not host/domain/IP/
  port/VPN exit/routing rule). Use the git identity from config; no AI
  co-author.
- Do not hand-edit `/etc`, `/nix/store`, `.git`, `/run/secrets`, or installed
  store copies (`~/.config/opencode/opencode.json`, `~/.pi/agent/settings.json`,
  `~/.pi/agent/mcp.json`). Edit the flake/module. The nvim `lazy-lock.json` is
  intentionally an out-of-store link to the repo; `:Lazy update` writes the
  repo copy. Do not create `xray.json` for kessel/mos/jedha: the config is the
  sops `xray.config`.
- Do not run `nixos-rebuild`, `nh`, `nix flake update`, `nix-collect-garbage`
  or `sudo`; tell the user. Read-only `systemctl status/list/show/cat`, `ssh`,
  `curl`, `journalctl` are fine.

## 11. Change workflows

### Add or remove an xray client

1. Read the host's sops `xray.config`; do not print keys/IDs.
2. Decrypt to a `0600` temp, edit only `.inbounds[] | .tag == "xhttp-in" |
   .settings.clients`, keep existing entries byte-identical where possible.
3. `jq` unique emails/IDs; `xray -test` with geodata; `sops set
   --value-file`; verify type/roundtrip and other secrets unchanged.
4. Deploy; subscription/traffic pick it up. Existing links/tokens must not
   change; verify hashes. New subscription tokens appear in the admin index
   after the timer (or `systemctl start xray-subscription`).

### Add a public web vhost

1. Add the TLS vhost to `hosts/mos-eisley/nginx/http.conf` (`:80` redirect +
   `127.0.0.1:8443 ssl`, ACME location, proxy to the local port).
2. Add the name to `security.acme.certs` in `hosts/mos-eisley/nginx.nix` and to
   the `wants`/`after`/`before` lists.
3. If the name must not go to xray, add it to `hosts/mos-eisley/nginx/stream.conf`
   (`name web;`). Never route the REALITY SNI to web.
4. If the backend is on jedha, it needs an xray `in-*` tunnel inbound and the
   matching nginx proxy port; see the existing services.
5. Build/deploy; `nginx -t` on the host; check cert and URL.

### Add a service on jedha

1. Add `hosts/jedha/<service>.nix`, import it in `hosts/jedha/default.nix`.
2. Bind `127.0.0.1`; set `StateDirectory` and permissions; sops for secrets.
3. Add firewall only if it must be reachable from the LAN; normally no.
4. If public, add the mos-eisley nginx vhost + xray tunnel port, or expose it
   through the existing desktop tunnel for local use.
5. Update §8/§2 here and the deploy notes.

### Add a host

1. Add a `nixosConfiguration` in `flake.nix`, a `hosts/<name>/` dir, hardware
   and disk config, and the modules it needs.
2. Add the host key to `.sops.yaml` and a `secrets/<name>.yaml` rule; set
   `sops.age.sshKeyPaths` or `keyFile`.
3. Add `/etc/hosts` entries (git-crypt `private-hosts.nix`) and, if it is a VPN
   exit, a client profile in `secrets/barnard-xray.yaml`.
4. Update this file and the host table.

### Change a secret

1. Identify the file and the consuming `sops.secrets` entry.
2. `sops -d` to a `0600` temp; edit only the target key; `sops set
   --value-file`; verify type, roundtrip and other keys.
3. Restart the consumer (`restartUnits` or a manual service restart after
   deploy); a oneshot may need `systemctl start`.
4. Never copy the plaintext into the repo or commit it.

### Change SNI/domain/cert

Treat these as one change: DNS A/AAAA, the REALITY `serverNames`, the nginx
`server_name`/cert SAN, the stream map, the client profiles and subscription
params/links. Run `xray -test`, `dig`, `openssl s_client`/`curl -v`, and test
an unknown SNI; it must reach web (TLS completes, possibly a cert mismatch),
not a REALITY EOF. Beware `.ru`/Apple/Microsoft serverNames: `xray -test` warns
about GFW blocking; own-domain consistency is deliberate.

## 12. Verification

- Format: `nixfmt --check <files>` (nixfmt is in system packages).
- Evaluate: `nix eval .#nixosConfigurations.<host>.config...` for the option.
- Build: `nix build --no-link .#nixosConfigurations.<host>.config.system.build.toplevel`.
  This is the real check; a full VPS build can take time, a unit/option eval is
  enough for a config-only change.
- Shell scripts: `writeShellApplication` runs shellcheck at build; build the
  unit or package.
- Xray: decrypt the config to `0600`, get `geoip.dat`/`geosite.dat` from
  `pkgs.v2ray-geoip`/`v2ray-domain-list-community`, run
  `XRAY_LOCATION_ASSET=<dir> xray -test -config <file>`. `Configuration OK` is
  required; warnings are listed in §7.
- Sops: type string/object as expected, normalized roundtrip, other secrets
  unchanged; never print values.
- Nginx: `nix build` catches evaluation, not syntax; after deploy run
  `nginx -t` and check the certificate/SNI with `curl`/`openssl`.
- Live: `systemctl status`, `journalctl -u`, `ss -ltnp`, `curl`, `mtr`;
  compare the deployed generation to the repo before claiming a change is live.
- Git: `git diff --check`, clean status, neutral subject; no secrets in the
  diff.

## 13. Deploy

`snix` (in `~/.local/bin`) wraps `nh os`:
`switch`, `boot`, `update`, `update-boot`, `clean`. `sapply`, `sboot`,
`supdate`, `sclean` are wrappers. Local:

```
sapply            # switch the current host, flake attr $USER
sboot
supdate           # flake update + switch; -b for boot
sclean
```

Remote (host name and address; `/etc/hosts` on desktops has the names):

```
sapply kessel kessel
sapply mos-eisley mos-eisley
sapply jedha jedha
```

The agent must not run these. The user runs them. A first kessel deploy of the
nginx-stream change can race the old xray on 443; nginx is ordered after xray,
but if it fails to bind, `systemctl restart nginx` after xray is active.

## 14. Gotchas

- Deployed state can lag the repo. `git log`/`git status` says what is
  committed; `systemctl`/`journalctl`/live config says what runs.
- Kessel is often down; barnard's default xray profile is kessel. If the local
  proxy fails while `xray-finland` is inactive, check `/var/lib/xray/profile`
  and switch to `finland`; don't debug the client config first.
- xray configs are sops; there is no `xray.json` for kessel/mos/jedha. Do not
  create one. The old kessel file and old generations may still exist in store
  history; rotate the REALITY key if that exposure matters.
- `xray-subscription` output is a symlink to a release dir; `ls -la
  /var/lib/xray-subscription` and the admin `index.tsv` are the truth. A
  pepper change changes all tokens; a bad config keeps the previous release.
  The 15-min timer is not a deploy hook; start the unit for immediate output.
- `xray-traffic` resets counters: stored TSV is safe, the slice since the last
  run is not. The first run after an xray restart can be empty.
- `xray`/REALITY: `freedom.domainStrategy` is deprecated; `nonIPQuery` still
  warns. The REALITY own-domain warning is expected for `.ru`; see §7.
- `docs-mcp`/`notes-mcp` indexes: no automatic sync. The bar's notes/docs
  buttons start `notes-mcp-update`/`docs-mcp-update`, which pause llama-swap
  (the chat model is unloaded), run the sync on `llama-embed-gpu` (`:5801`),
  then resume. A check every 15 min marks a button orange. A just-written note
  is read by path. The notes library excludes `memory/`, `_meta`, templates.
- `neovim`'s `lazy-lock.json` is out-of-store: `:Lazy update` writes the repo.
  On the servers the link points into `/root/nixos-config`, which every deploy
  recreates, so plugin updates made there do not survive; update on a desktop.
- the theme menu is `mod+a` then `y` (`quickshell/menus/Themes.qml`), the font
  menu `mod+a` then `f` (`menus/Fonts.qml`). they run `theme-apply` and
  `font-apply`, which repoint `~/.local/state/hypr-theme` and
  `~/.local/state/hypr-font` and rewrite the json under `~/.cache` in place
  (the home-manager activation no longer deletes it, so quickshell's FileView
  watch survives switches); the bar's colors and the menus (FileView with a
  short reload debounce), the hyprland borders and background, `color-scheme`/
  icon theme, the gtk apps (dconf), kitty (SIGUSR1), the x resources, the
  running neovims (server socket, `User DesktopTheme`), the lock screen
  (`look-apply` writes `~/.cache/hypr-theme/hyprlock.conf`) and, on the next
  start, qt apps (the regenerated `~/.cache/hypr-theme/qt6ct.conf`) change.
  the font menu opens with the cursor on the current font. the pick survives
  boots and routine switches: the activation keeps the state link when it
  differs from the default recorded in `hypr-theme-configured` and
  `hypr-font-configured`, and applies a new default only when
  `dotfiles.appearance.theme` or `font.family` changes. to force the configured
  default, remove the state link or pick the default from the menu. the browser
  is textfoxy's own theme, `theme-apply` does not touch it. sddm's theme copies
  the palette and font at `display-manager` start and `sddm-look-sync.path`
  updates `/run/sddm-look/themes/quickshell/Theme.qml` on picks, so the next
  greeter follows them too.
- sddm checks `display-manager.preStart` three times (0.2 s apart) for
  `/dev/input/by-path/*-event-kbd` with `ID_INPUT_KEYBOARD=1` in udev's
  database, then starts anyway if none is found; `usbhid` and `hid_generic`
  are in `boot.initrd.kernelModules` (in `availableKernelModules` alone they
  only sit in the initrd and load after switch-root). the greeter/Weston lingers 5 s
  after login in SDDM 0.21 (hardcoded `QTimer::singleShot(5000, ...)`), not a
  delay of the VT switch. plymouth's `hud` script theme runs from initrd to
  sddm; `boot.plymouth.enable` adds `splash` to the kernel command line.
- SDDM 0.21 theme metadata reads `MainScript`, `ConfigFile`,
  `TranslationsDirectory` and `QtVersion` (default 5); keep `QtVersion=6` or
  the daemon looks for `sddm-greeter` instead of `sddm-greeter-qt6`, logs
  `requires missing .../sddm-greeter. Using fallback theme.` and shows the
  built-in greeter. The theme also carries `Type=sddm-theme` and
  `Theme-API=2.0`; theme QML sees injected `sddm`, `userModel` (`name`,
  `lastUser`, `lastIndex`) and `sessionModel` (`lastIndex`). `sddm-look-sync`
  reads the state links, not the cache copies, and `display-manager.preStart`
  seeds `/run/sddm-look` before the greeter starts. Greeter hints are a
  `RowLayout` spanning the 340 px grid with `Layout.fillWidth` spacers (first
  letter flush left, last flush right) and a `MouseArea` inside each action
  `Text`; a nested `Row` or a `MouseArea` side by side inside a positioner
  made the whole hint line disappear under sddm-greeter. The theme can be
  checked without logout with `sddm-greeter-qt6 --test-mode --theme
  /run/current-system/sw/share/sddm/themes/quickshell` (or the
  `/run/sddm-look/...` copy after `sddm-look-sync`). For a screenshot run a
  nested Hyprland on its own socket (`HYPRLAND_NO_SYSTEMD=1 Hyprland --config
  <rendered lua>`, then `WAYLAND_DISPLAY=wayland-2 grim ...`); headless
  weston's `weston-screenshooter` hangs. `Hyprland --verify-config -c` only
  works on the rendered lua: template placeholders `@bg-rgb@` are rejected
  as invalid colors.
- hyprlock 0.9.7: `shape border_size` and input `outline_thickness` add
  outside `size`; `#` starts a hyprlang comment (a `#hex` Pango span breaks
  the config, labels use `color = rgb(...)` separately), and input
  placeholder/fail text uses Pango markup `size='10752'` (10.5pt) because
  the default is field height / 4. The lock screen has no labels or icons,
  only the input field centered in the card. Its `animations` block sets a
  short linear `fadeOut` (2 = 200ms); hyprlock's default 800ms fadeOut made
  the desktop look dimmed for about a second after unlock.
- hypridle locks at 600 s and disables DPMS in a separate 610 s listener, so a
  failed `loginctl lock-session` does not keep the screens on and the lock
  screen is up before the panels turn off. Apps' own idle inhibitors (Kodi,
  browsers and mpv while playing) hold the timer; do not add broad
  `idle_inhibit = "fullscreen"` or fakefs `idle_inhibit = "focus"` window
  rules, they kept paused fullscreen videos and a focused Kodi window awake
  forever. Only real-fullscreen games (`steam_app_*`, `gamescope`) get the
  rule.
- Plymouth 26.134.222 script theme: `Image.Rotate` takes radians; the NixOS
  module copies the theme and `script.so` into initrd and `plymouthd.conf`
  gets `Theme=hud`; `modulesClosure` must contain `usbhid` and `hid_generic`.
- home-manager activation has no system profile in PATH: invoke packages
  through their store paths (`appearance.lookApply`), never by bare command
  name.
- the dconf profile locks the gtk theme and the cursor only; the icon theme,
  the font and `color-scheme` are defaults in the user database, because
  `theme-apply` and `font-apply` write them with `gsettings` (a locked key
  makes that write fail silently).
- the llama bar glyph opens a menu under itself (`menus/LlamaStatus.qml`) with
  the speeds, prefill, context and memory and an unload button. the glyph and
  the menu cover both local engines: llama-swap, whose numbers come from the
  model's `/slots` and the `llama-swap` journal (`prompt processing`,
  `print_timing`), and the rustingstrata user service, whose numbers come from
  its `/api/stats` (`quickshell/Strata.qml`). `s` or the tabs switch pages;
  the bar shows the live rate of whichever one decodes.
- `opencode`'s config is a store symlink; edit the module. `pi` overwrites
  `settings.json`/`mcp.json` on switch. Both use xray `10808`; loopback is
  direct.
- `anki` MCP is the AnkiMCP addon's local HTTP server on `127.0.0.1:3141`, not
  the sync server. Anki must be open; the addon cache is under
  `~/.local/share/Anki2/ankimcp/`.
- `mcp-searxng` sends every uncached `web_url_read` through FlareSolverr first;
  a hard Cloudflare page can take up to a minute. Search engines are separate:
  they still go through xray and their own rate limits.
- `vault-git` commits the Obsidian vault every 10 min and the Obsidian plugin
  also commits; don't edit `.obsidian` or vault git internals.
- `qBittorrent`/`metube`/`betanin`/`beets` share media dirs and group `media`;
  paths and triggers are in the host files. `beets-trash` runs hourly.
  `metube-refresh` pulls the metube image daily and restarts the container only
  when the digest changed (the bundled yt-dlp goes stale and youtube changes
  break format extraction); the queue survives in `STATE_DIR`. metube itself
  downloads directly, youtube is left to zapret; the xray proxy only brought
  bot checks and region blocks, and its mixed inbound is for services like
  betanin that cannot reach their API directly. a `proxy` preset
  (`YTDL_OPTIONS_PRESETS_FILE`) is picked per download for the tracks youtube
  blocks in russia.
- `jedha-tunnel` is a desktop SSH tunnel/sshfs to jedha; the host is in
  git-crypt, the ports are local. It is separate from the mos-eisley xray
  tunnel.
- `nixpkgs-hypr` is pinned; don't move the compositor/shell with a global
  update. The craft AppImages are updated by `nix run .#update-craft-apps`.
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
- Sops + git-crypt is double encryption for `secrets/**`; the working tree is
  plaintext, the git blob is encrypted. `git-crypt status` is the check.
- The desktop keeps one link live: `network-link-boot` picks by the cable at
  boot and the wi-fi menu switches at runtime; metric 100 vs 600 still orders
  them. Power save is a `wifi-powersave-off` oneshot, not an iwd setting: check
  with `iw dev wlan0 get power_save`.
- `iwd` 3.12 removed `iwctl device ... set power on|off`; use
  `set-property Powered on|off`. The boot link unit and the wifi menu scripts
  depend on it.
- The repo is public: commit messages must not name a host, domain, IP, port,
  VPN exit or routing rule. Code comments must not add new secrets.
- kiss-translator >= 2.2.9 no longer runs custom Request/Response hook
  scripts (MV3), so its Custom service type cannot speak the LibreTranslate
  protocol anymore: it POSTs `{text|texts, from, to}` with the key in the
  Authorization header, and LibreTranslate only reads `q`/`source`/`target`/
  `api_key` from the body, limiting keyless requests per IP. The `kt-adapter`
  unit on mos-eisley (`hosts/mos-eisley/kt-adapter.nix`) bridges the two
  behind `location /kt` on lt.vxrnt.ru and passes the bearer key through as
  `api_key`; point the extension's Custom URL at that location, not at
  `/translate`.

## 15. Maintaining this file

When you change anything that a future agent would otherwise have to rediscover,
update the matching section in the same commit:

- hosts/roles → §2; pins/modules → §3–5; secrets → §6; xray/routing/links → §7;
  services/ports → §8; network/DNS → §9; workflows → §11; gotchas → §14.
- Update `Last full review:` at the top.
- Prefer a file path over a copied fact; if you cannot verify a statement, do
  not write it as fact.
- If this file and the code disagree, fix this file to match the code, and
  mention the discrepancy in the commit body if it matters.
