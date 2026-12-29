# NixOS layer

Part of the repository map in `AGENTS.md`; read this when touching
`modules/nixos/`, a host's NixOS config, the desktop session/theme/greeter, the
shared NixOS services or the desktop network.

`modules/nixos/default.nix` is imported by every host. It only imports modules
that are off until a host enables them:

- `doh` + `doh/local-doh` — dnscrypt-proxy on `127.0.0.1:5053` over DoH,
  systemd-resolved pointed at it, local DoH endpoint `127.0.0.1:3053` for
  browsers; see `modules/nixos/doh/`.
- `small-disk` — weekly GC, store optimise, 3 generations, no docs; for the VPS.
- `kiss-worker` — KISS-Translator sync server; state in `/var/lib/kiss-worker`.
- `xray-geodata` — provides `geoip.dat`/`geosite.dat` to `services.xray` via
  `XRAY_LOCATION_ASSET`.
- `xray-traffic` — per-user traffic sampler/CLI; see `docs/xray.md`.
- `xray-subscription` — per-user subscription renderer; see `docs/xray.md`.

`modules/nixos/desktop/` is imported only by barnard and dash. It adds the
desktop options (`videoDrivers`, `fontSize`), locale/timezone, desktop users and
groups, sudo policy, SDDM, PipeWire, fonts, GTK/Qt themes, XDG/MIME/portals,
QMK, udevil, libvirt, Syncthing, RGB-off, the Hyprland session and the AI/MCP
stack. Hosts turn features on with `dotfiles.*`.

`modules/nixos/appearance/` owns the fixed look: gruvbox dark and JetBrains
Mono Nerd Font, exposed read-only as `dotfiles.appearance.colors` and
`font.family`. One palette lives in `default.nix`; `fill` replaces
`@bg@`-style tokens in the templates and the module builds one store bundle —
gtk css, qt6ct conf/colors/qss, kitty colors, zathura, hyprlock, the x
resources, the yazi flavor and the quickshell theme tokens. Every app config
points straight at `${appearance.bundle}/...`; there are no other themes, no
runtime `theme-apply`/`font-apply`, no state links and no theme or font menus.
The bar uses the same font as the rest of the desktop. gtk and qt read their
colours from the bundle's own files, not from dconf; the locked dconf profile
holds the fixed gtk theme, icon theme, font and `color-scheme`. The removed
switching code is kept outside git in `archive/theme-font-menus/`.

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
`modules/nixos/sddm.nix` builds it as theme `quickshell` with the fixed palette
and font in its `Theme.qml`; `display-manager.preStart` makes three quick udev
checks for a real keyboard (0.2 s apart) and starts anyway if none is found
(the boot `usbhid`/`hid_generic` modules are loaded from initrd in
`desktop/boot.nix`). The theme package is installed through
`environment.systemPackages`, and SDDM finds it in its default theme directory.
The lock screen in
`modules/nixos/appearance/templates/hyprlock.conf` uses the same card fill,
border, wallpaper, veil, palette and font with just the 340×34 field centered
in a 380×74 opaque card (no labels or icons); it is generated into the
appearance bundle and `hypridle` runs `hyprlock` with the default
`/etc/xdg/hypr/hyprlock.conf` link.
The greeter and lock screen were audited on 2026-12-15 against SDDM 0.21.0 /
Qt 6.12.0, hyprlock 0.9.7 and Quickshell 0.3.2 and rendered in test-mode and
nested Hyprland; the version-specific details are in the gotchas below.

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
`iw` call is one no-password sudo rule). `hosts/jedha/network.nix` repeats the
same `network-link-boot` and `wifi-powersave-off` units with its own
`enp0s31f6`/`wlan0` pair; there is no runtime network menu on the headless
host.

`modules/nixos/hyprland/` is the session: Hyprland + Quickshell from
`pkgs-hypr`, config in `/etc/xdg/hypr` and `/etc/xdg/quickshell/hyprland`,
QML shell/menus/widgets in `quickshell/`, helper scripts in
`quickshell/scripts/`, keybind pages in `keys.conf`. `hyprland.lua` starts the
shell, lock and idle. `Features.qml` is generated at build time (jarvis off) and
`keys.conf` has jarvis's line removed. The desktop has `hypr-askpass`,
`hypr-dmenu`, `hypr-pinentry`, `hypr-keymap` (the keymap menu's VIA raw HID
and XKB legends), `wall-*`, screenshot/record and the `proxychains-xray`
config. The desktop overlay pins `mpv-config` (and
`lazygit`, currently off until the flake's go catches up) and adds the
`ssh`/`ocr` wrappers from `desktop/overlays`. The run menu (`Run.qml`) focuses
the app's window when it has one, on any tag or a hidden tag, and starts the
command detached otherwise; background apps whose desktop entry re-activates
them (`element`, `steam`) open their window on that second start.

Other shared modules:

- `llama-swap` — local OpenAI-compatible gateway on `127.0.0.1:11434`, config
  validated at build time from `config.yaml`; models/aliases/contexts live
  there. ROCm/Vulkan choice and the iGPU hiding are in `default.nix`. It runs
  as the desktop user (`username`) rather than a dynamic user so the
  quickshell menu can read `drm-total-vram` from its llama-server `fdinfo`;
  the filesystem/process hardening stays, but the service inherits the user's
  supplementary groups, and its cache is `/var/cache/llama-swap-<user>`.
- `llama-swap/searxng.nix` — SearXNG on `127.0.0.1:11433`, outgoing through
  xray `10808`; the agent web search tool. Google CSE is the main engine;
  Mwmbl, Mojeek and Seznam are enabled as fallbacks, while Brave, DuckDuckGo,
  Wikidata and Wikipedia are removed (see Gotchas).
- `docs-mcp` — docs index container, MCP on `127.0.0.1:6280`, embeddings from
  llama-swap, sources in `sources.nix`. Both agents' global rules require
  `list_libraries` as the first call on library tasks (before memory,
  context7, web search or code written from memory), then `search_docs` for
  a listed library; the server instructions in `default.nix` carry the same
  priority.
  Read-only for agents; refreshed by hand from the bar. The server
  instructions carry the `descriptions` map from `sources.nix` (what each
  library holds) plus the tool semantics, so a client learns the names and
  their scope without an extra call. `fetch_url` is enabled on both agents
  (one live page as markdown, nothing indexed; upstream refuses private
  addresses), and for a missing library the agent only proposes name + URL
  to the user in chat — it cannot queue or scrape anything (the queue tree
  is root-only, below).
- `notes-mcp` — the Obsidian vault in its own container, MCP on
  `127.0.0.1:6281`; libraries `notes`, `self`, `wiki`. Refreshed by hand from
  the bar. A note just written is read by path, not search. `fetch_url` is
  enabled here too, through the same xray proxy as `docs-mcp`.
- `mcp-update` — the bar's two manual index updates: a check timer marks a
  button orange, a click waits for the current llama-swap request to finish,
  then syncs notes/docs on the GPU (`llama-embed-gpu` on `127.0.0.1:5801`,
  while llama-swap is paused). The docs click syncs only entries whose
  sources key changed; a right click on the docs button
  (`docs-mcp-refresh`) also refreshes every unchanged github/web source
  against upstream. The same machinery runs the docs queue
  (`docs-mcp-queue`/`docs-mcp-queue-now`): libraries queued by hand (root)
  in `/var/lib/docs-mcp-queue` are scraped on the GPU embed with
  `--replace`, strict https-only JSON in, records and logs under
  `done/`/`failed/`; the sources sync preserves queued libraries as
  hand-added until one is promoted into `sources.nix`. Agents cannot queue
  or scrape at all — the queue tree is root-only and the timer/path units
  are not auto-enabled; an agent only proposes a library (name + URL) to
  the user, who decides if and when to add it and starts the queue himself
  (`systemctl start docs-mcp-queue.service` for now+pending,
  `docs-mcp-queue-now.service` for now only).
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
  host file; DP-1 is off so weston's first enabled output, DP-2, the main
  right monitor, gets the greeter), xray client in `hosts/barnard/xray.nix`.
- `hosts/dash`: NVIDIA/Intel desktop, Hyprland, zapret; no sops/xray.
- `hosts/kessel`: disko, network, camouflage nginx, xray server/subscription/
  traffic, package set, small-disk.
- `hosts/mos-eisley`: disko, network, nginx + ACME + stream, xray server,
  subscription/traffic, small-disk.
- `hosts/jedha`: media/services, docker, network, xray client, sops, the
  `mail.nix` Roundcube container `mail` (nginx inside on 10.200.0.2:8080), the
  host nginx on loopback 8444/8445 and dnsmasq on the veth. LibreTranslate is
  pinned to a frozen nixpkgs and locally patched for batch speed; see
  `hosts/jedha/libretranslate`.

## Gotchas

- `docs-mcp`/`notes-mcp` indexes: no automatic sync. The bar's notes button
  starts `notes-mcp-update`; the docs button's click starts
  `docs-mcp-update` (sync only: entries whose key changed are scraped,
  unchanged ones are skipped with no fetch at all) and a right click starts
  `docs-mcp-refresh` (the same sync, plus a refresh of every unchanged
  github/web source — one conditional request per stored page, for upstream
  edits `sources.nix` knows nothing about). Both wait for an active
  llama-swap request to finish, pause llama-swap (the chat model is
  unloaded), run on `llama-embed-gpu` (`:5801`), then resume. A check every
  15 min marks a button orange (for docs: the sources key differs, or the
  last success is a week old — the weekly orange is the refresh reminder).
  A just-written note is read by path. The notes library excludes `memory/`,
  `_meta`, templates.
- SearXNG engines: `outgoing.request_timeout = 8.0`, since the default 3 s
  leaves too little for the xray hop (`extra_proxy_timeout` only applies to
  Tor). Brave is removed because it answers 429 through the exit and now wraps
  each result url in a `/go/v1` token only its own frontend resolves;
  DuckDuckGo variants, Wikidata and Wikipedia are removed (captcha, 403, 429).
  Mwmbl, Mojeek and Seznam ship disabled or inactive and are enabled so a
  Google CSE 429 on the exit still leaves real results.
- the shell has no theme or font menus: the look (gruvbox dark, JetBrains
  Mono Nerd Font) is fixed at build time in `modules/nixos/appearance`, with
  no state links or runtime apply scripts. the removed menu/theme code is
  archived outside git under `archive/theme-font-menus/`.
- the keymap menu (`mod+apostrophe`, right click on the bar's `[EN]`/`[RU]`):
  `Keymap.qml` runs `hypr-keymap` once on open. the helper reads the dynamic
  VIA keymap over raw HID (`usage_page 0xFF60`) for the 56
  `keebio/iris_ce/rev1` matrix positions and compiles the main keyboard's
  `hyprctl -j devices` RMLVO (`us,ru`) with libxkbcommon for the EN/RU
  legends. all-transparent layers are skipped. `SP_1`/`SP_2` are
  `QK_TRI_LAYER_LOWER`/`QK_TRI_LAYER_UPPER` (`0x7C77`/`0x7C78`); where they
  are `KC_TRNS` on another layer the base layer's layer key stays visible.
  the YAMLs in `modules/nixos/qmk/` are only for keymap-drawer, not this menu.
- askpass/pinentry/dmenu serialize concurrent callers with flock in a
  private runtime dir (`$XDG_RUNTIME_DIR`, else `/run/user/$(id -u)`)
  because the QML IPC signals carry no request id; a killed
  askpass/pinentry calls `askpass cancel` so its prompt closes. pass copies
  write the secret to a private runtime file and a detached helper
  reads/deletes it (no secret in argv); the wifi password connect goes over
  stdin to `scripts/wifi-connect` (expect driving iwctl's connect command),
  not `iwctl --passphrase` argv. record keeps pid/mode and its fifo under
  the runtime dir's `hypr-record-$(id -u)` with flock and a private fifo dir.
- sddm checks `display-manager.preStart` three times (0.2 s apart) for
  `/dev/input/by-path/*-event-kbd` with `ID_INPUT_KEYBOARD=1` in udev's
  database, then starts anyway if none is found; `usbhid` and `hid_generic`
  are in `boot.initrd.kernelModules` (in `availableKernelModules` alone they
  only sit in the initrd and load after switch-root). the greeter/Weston lingers 5 s
  after login in SDDM 0.21 (hardcoded `QTimer::singleShot(5000, ...)`), not a
  delay of the VT switch. plymouth's `hud` script theme runs from initrd to
  sddm; `boot.plymouth.enable` adds `splash` to the kernel command line.
  weston kiosk puts the greeter on the first enabled output
  (`weston_shell_utils_get_default_output`), and `mode=off` prunes an output
  from the compositor list; the `[output]` section for DP-1 with `mode=off`
  keeps the greeter on DP-2, the main right monitor.
- SDDM 0.21 theme metadata reads `MainScript`, `ConfigFile`,
  `TranslationsDirectory` and `QtVersion` (default 5); keep `QtVersion=6` or
  the daemon looks for `sddm-greeter` instead of `sddm-greeter-qt6`, logs
  `requires missing .../sddm-greeter. Using fallback theme.` and shows the
  built-in greeter. The theme also carries `Type=sddm-theme` and
  `Theme-API=2.0`; theme QML sees injected `sddm`, `userModel` (`name`,
  `lastUser`, `lastIndex`) and `sessionModel` (`lastIndex`). `Theme.qml` is
  filled at build time into the theme package. Greeter hints are a
  `RowLayout` spanning the 340 px grid with `Layout.fillWidth` spacers (first
  letter flush left, last flush right) and a `MouseArea` inside each action
  `Text`; a nested `Row` or a `MouseArea` side by side inside a positioner
  made the whole hint line disappear under sddm-greeter. The theme can be
  checked without logout with `sddm-greeter-qt6 --test-mode --theme
  /run/current-system/sw/share/sddm/themes/quickshell`. For a screenshot run a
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
- the dconf profile locks gtk theme, icon theme, font, cursor and
  `color-scheme`; nothing writes them at runtime, so stale values in the user
  database do not win.
- the llama bar glyph opens a menu under itself (`menus/LlamaStatus.qml`) with
  the speeds, prefill, context and memory and an unload button; `mod+shift+i`
  opens the same menu in the corner. the numbers come from the
  model's `/slots` and the `llama-swap` journal (`prompt processing`,
  `print_timing`). the bar shows the live rate while it decodes. the gpu line shows the edge temperature
  (`hwmon temp1_input`, polled with the vram in `Llama.qml`) next to the busy
  percent, colored blue/aqua/yellow/red in the gruvbox palette, red at
  95 °C, five below the RX 7800 XT's `temp1_crit` of 100 °C. the llama share
  of the ram bar is `RssAnon + RssShmem` of the chat `llama-server` (mmap
  page cache and the embed server excluded); its vram share is
  `drm-total-vram` from the process fdinfo, the whole process with draft and
  mmproj, not a baseline delta.
- a vision model with `--mmproj` and `--no-mmproj-offload` encodes images
  on the cpu: text prefill on its target keeps the gpu busy, while the image
  chunk (anywhere in the prompt) leaves it idle and takes seconds to minutes
  at ~7 t/s. the menu's `prefill` tile turns into `vision` with `cpu` and
  `mmproj` for the quiet-gpu prefill, held two seconds so a stale sample does
  not flash, with a running bottom bar and `analyzing image` in the state
  line. the flags come from the model's `/running` cmd (`Llama.qml` has
  `hasVision` and `visionCpu`). gpu mmproj models are not labelled: their
  encode is fast and indistinguishable from text prefill without a
  llama.cpp patch.
- The desktop keeps one link live: `network-link-boot` picks by the cable at
  boot and the wi-fi menu switches at runtime; metric 100 vs 600 still orders
  them. Power save is a `wifi-powersave-off` oneshot, not an iwd setting: check
  with `iw dev wlan0 get power_save`.
- `iwd` 3.12 removed `iwctl device ... set power on|off`; use
  `set-property Powered on|off`. The boot link unit and the wifi menu scripts
  depend on it.
- zapret on barnard uses `general (ALT12)` with `youtubeWs = "ws-disorder"`: without the WS profile YouTube opens but video stalls on the home ISP; `ALT14` and the other built-in configs failed repeated direct playback; details in the vault note `zapret2-youtube-strategy-probe`.
