# Dotfiles

A personal NixOS flake for five machines: two desktops, two VPS and a home
server. The bootloader, disks, network, DNS, desktop session, services, and the
OpenCode/pi setup are all declared here. A machine is rebuilt from the flake,
not patched by hand.

```
flake.nix          five hosts, input pins, overlays, home-manager wiring
flake.lock         the pinned revisions
hosts/<host>/      per-machine config: hardware, disks, host-only services
modules/nixos/     shared NixOS modules, switched on per host
modules/home/      home-manager modules for the two desktops
secrets/           sops files and git-crypt material
AGENTS.md          the detailed map for working on the repo
```

## Machines

| host | role |
|---|---|
| `barnard` | main desktop, AMD. Hyprland/Quickshell, Kodi with the `*arr` stack, the local AI stack and docs/notes indexes, xray client with switchable exits. |
| `dash` | second desktop, NVIDIA + Intel hybrid. The same Hyprland and home-manager setup, with zapret instead of an xray client. |
| `kessel` | US VPS, the main VPN exit. REALITY server behind nginx stream, a camouflage site, subscription files and traffic accounting. |
| `mos-eisley` | FI VPS, the public web edge. TLS vhosts with ACME, its own xray exit, and tunnel inbounds that reach jedha. |
| `jedha` | home media server. Music, books, torrents, translation, sync and a Telegram bot; a client of the xray network. |

`barnard` and `jedha` go out through the VPS exits; `dash` uses zapret;
`mos-eisley` also carries the public vhosts back to `jedha` over xray.

## The pieces

- **Desktop session** (`modules/nixos/hyprland`, `modules/nixos/desktop`):
  Hyprland with a Quickshell bar, menus, notifications and live wallpapers;
  lock and idle; SDDM, fonts, GTK/Qt themes, QMK keymaps, PipeWire, gaming and
  virtualisation.
- **Home environment** (`modules/home`): LibreWolf and Firefox via textfoxy,
  with the app-window, container toggle and mpv-pip extensions; neovim, zsh,
  kitty, yazi, mpv, Thunderbird, Element; gopass, vault-git and the token usage
  dashboard services; the `snix`/`sapply` deploy helpers and small local
  scripts.
- **Network and DNS** (`modules/nixos/doh`, `modules/nixos/desktop/network.nix`):
  dnscrypt-proxy over DoH as the only resolver, a local DoH endpoint for the
  browsers on the desktops, iwd and networkd with the cable preferred over wifi.
- **VPN and edge** (`modules/nixos/xray-*`, `hosts/kessel`, `hosts/mos-eisley`):
  REALITY + xhttp servers, an nginx stream that sends REALITY SNI to xray and
  everything else to the web vhosts, a client that switches profiles on
  barnard, per-user subscription files and traffic stats.
- **Local AI** (`modules/nixos/llama-swap`, `modules/nixos/docs-mcp`,
  `modules/nixos/notes-mcp`): llama-swap as an OpenAI-compatible gateway over
  llama.cpp, with ROCm and Vulkan builds plus stable-diffusion.cpp; SearXNG for
  web search; read-only indexes of library docs and the Obsidian vault for the
  agents.
- **Agents** (`modules/home/programs/opencode`, `modules/home/programs/pi`):
  configs, skills and commands, with the provider keys decrypted from sops.
- **Media server** (`hosts/jedha`): navidrome, beets and betanin for music;
  kavita for books; qBittorrent and metube feeding the library; koito,
  libretranslate with a subtitle translator, Anki sync, Obsidian LiveSync and
  the KISS worker.
- **Secrets** (`secrets/`, `.sops.yaml`): sops-encrypted files for values,
  git-crypt for files that hold addresses and other private settings.

## How it is put together

`nixpkgs` unstable supplies the system. Modules under `modules/nixos` are off
until a host enables them through `dotfiles.*` or `services.*`; the two
desktops also load `modules/nixos/desktop` and home-manager.

A few inputs are pinned apart on purpose:

- Hyprland, Quickshell and their mesa/portal come from a fixed nixpkgs rev, so
  a session update is a deliberate, tested change.
- xray, llama.cpp/llama-swap and stable-diffusion.cpp each have their own
  locked input: `nix flake update nixpkgs` cannot move the VPN or the model
  server by accident.
- The StoryTold apps (DeckCraft, FigCraft, Photocraft, ...) are upstream
  AppImages wrapped in an overlay. `nix run .#update-craft-apps` bumps their
  versions and hashes.

## Build and deploy

Requires Nix with flakes. The wrappers call `nh os`; `sapply`, `sboot`,
`supdate` and `sclean` live in `modules/home/local/sh`:

```
sapply                # build and switch this machine
sboot                 # build, apply on the next boot
supdate               # flake update, then switch (-b for boot)
sclean                # gc, old generations, optimise the store
```

A server is built on the desktop and copied over ssh; the flake attribute and
the ssh name are the same, with the address in `/etc/hosts`:

```
sapply kessel kessel
sapply mos-eisley mos-eisley
sapply jedha jedha
```

Without the wrappers, `nixos-rebuild switch --flake .#<host>` does the same
locally. `nix build .#llama-cpp-rocm` and `.#llama-cpp-vulkan` build the engine
on its own.

## Secrets

Values are sops-encrypted files (YAML and JSON) under `secrets/`, decrypted to
`/run/secrets` at activation. Some files (server addresses, a few host
settings) are git-crypt: plaintext in the working tree, encrypted in the git
object. Neither kind is committed in the clear, and keys never enter the store.

## Before changing anything

`AGENTS.md` is the detailed map: per-host services, the xray invariants, ports,
secret files, workflows and gotchas. It is kept in sync with the code; read the
relevant host or module file as well.
