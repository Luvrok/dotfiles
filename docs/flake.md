# Flake, pins and overlays

Part of the repository map in `AGENTS.md`; read this when changing `flake.nix`,
inputs, pins, overlays, package sets or upgrade commands.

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

## Gotchas

- `nixpkgs-hypr` is pinned; don't move the compositor/shell with a global
  update. The craft AppImages are updated by `nix run .#update-craft-apps`.
