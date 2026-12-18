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
`theme-apply <name>` does the same at runtime; the mode also sets the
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
  host file; DP-1 is off so weston's first enabled output, DP-2, the main
  right monitor, gets the greeter), xray client in `hosts/barnard/xray.nix`.
- `hosts/dash`: NVIDIA/Intel desktop, Hyprland, zapret; no sops/xray.
- `hosts/kessel`: disko, network, camouflage nginx, xray server/subscription/
  traffic, package set, small-disk.
- `hosts/mos-eisley`: disko, network, nginx + ACME + stream, xray server,
  subscription/traffic, small-disk.
- `hosts/jedha`: media/services, docker, network, xray client, sops, no nginx.
  LibreTranslate is pinned to a frozen nixpkgs and locally patched for batch
  speed; see `hosts/jedha/libretranslate`.

## Gotchas

- `docs-mcp`/`notes-mcp` indexes: no automatic sync. The bar's notes/docs
  buttons start `notes-mcp-update`/`docs-mcp-update`, which pause llama-swap
  (the chat model is unloaded), run the sync on `llama-embed-gpu` (`:5801`),
  then resume. A check every 15 min marks a button orange. A just-written note
  is read by path. The notes library excludes `memory/`, `_meta`, templates.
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
- The desktop keeps one link live: `network-link-boot` picks by the cable at
  boot and the wi-fi menu switches at runtime; metric 100 vs 600 still orders
  them. Power save is a `wifi-powersave-off` oneshot, not an iwd setting: check
  with `iw dev wlan0 get power_save`.
- `iwd` 3.12 removed `iwctl device ... set power on|off`; use
  `set-property Powered on|off`. The boot link unit and the wifi menu scripts
  depend on it.
