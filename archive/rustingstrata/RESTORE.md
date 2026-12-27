# Restoring rustingstrata

RustingStrata (the pure-Rust GGUF engine for MoE models, its own chat page on
`127.0.0.1:11435`) was removed from the flake on 2026-12-27. Everything it
added is archived under `files/` here, at its original path. This file is the
checklist to put it back; do the edits, then tell the user to rebuild
(`sapply` / `snix switch`) — do not run rebuilds, `nix flake update` or
`sudo` yourself.

State that was never in the repo and is untouched by the removal:
`~/.local/share/rusting_strata` (router copy, chat history) and
`~/.cache/rusting_strata` (kernel cache) on barnard.

## 1. Files to copy back verbatim

From `archive/rustingstrata/files/` to the same paths in the repo root:

- `modules/nixos/desktop/rustingstrata.nix`
- `modules/nixos/desktop/rustingstrata.desktop`
- `modules/nixos/desktop/rustingstrata.svg`
- `modules/home/services/rustingstrata.nix`
- `modules/home/services/rustingstrata-router.toml`
- `modules/nixos/hyprland/quickshell/Strata.qml`

## 2. flake.nix

Re-add the input (after `nixpkgs-sd`):

```nix
    # RustingStrata, the pure-rust engine for moe models that do not fit in
    # vram (RustingStudio/RustingStrata). no flake upstream, so the source is
    # an input and modules/nixos/desktop/rustingstrata.nix builds it; bump
    # with `nix flake update rustingstrata-src`
    rustingstrata-src = {
      url = "github:RustingStudio/RustingStrata";
      flake = false;
    };
```

Add `rustingstrata-src,` to the `outputs` argument list, and the overlay
entry (in the `pkgs` overlay, after the gopass override):

```nix
              # the moe engine, built from its input's own Cargo.lock: no
              # version or hash to touch on a bump
              rustingstrata = final.callPackage ./modules/nixos/desktop/rustingstrata.nix {
                src = rustingstrata-src;
              };
```

And the standalone package output:

```nix
      # the engines alone can be built and tested before a switch:
      # `nix build .#llama-cpp-rocm`, `.#llama-cpp-vulkan` or `.#rustingstrata`
      packages.${system} = {
        inherit llama-cpp-vulkan llama-cpp-rocm;
        inherit (pkgs) rustingstrata;
      };
```

Then the lock needs the node back: tell the user to run `nix flake lock`
(it re-adds the `rustingstrata-src` node). The pin at removal was rev
`1430b0515f5403d40064b119c18d6034b43e5dc7` (owner `RustingStudio`, repo
`RustingStrata`, `flake = false`); for that exact rev, put it in the url:
`github:RustingStudio/RustingStrata/1430b0515f5403d40064b119c18d6034b43e5dc7`.

## 3. NixOS side

- `modules/nixos/desktop/options.nix`: re-add
  `options.dotfiles.rustingstrata.enable = lib.mkEnableOption "the rustingstrata user service and its model router";`
  (with its comment about the router pointing at the host's model collection).
- `modules/nixos/desktop/packages.nix`: re-add `rustingstrata` to the
  `# --- ai ---` group in the desktop package list.
- `hosts/barnard/default.nix`: re-add `dotfiles.rustingstrata.enable = true;`

## 4. Home side

- `modules/home/services/default.nix`: re-add `./rustingstrata.nix` to imports.
- `modules/home/programs/opencode/opencode.json`: add `"rustingstrata"` back
  to `enabled_providers`, restore the `_comment` sentence about the router,
  and re-add the provider block:

```json
    "rustingstrata": {
      "name": "rustingstrata (local)",
      "package": "aisdk:@ai-sdk/openai-compatible",
      "settings": {
        "baseURL": "http://127.0.0.1:11435/v1",
        "apiKey": "none"
      },
      "models": {
        "qwen4-q4": {
          "name": "Qwen4 35B-A3B UD-Q4_K_XL",
          "capabilities": {
            "tools": true,
            "input": ["text"],
            "output": ["text"]
          },
          "limit": {
            "context": 131072,
            "output": 16384
          }
        }
      }
    },
```

  (The router file decides which model names exist; keep the provider model
  ids in sync with `rustingstrata-router.toml` sections.)

## 5. Quickshell bar

`Strata.qml` is copied back in step 1. The two files that referenced it were
edited to llama-only; the pre-edit copies are archived at
`files/modules/nixos/hyprland/quickshell/widgets/LlamaBar.qml` and
`files/modules/nixos/hyprland/quickshell/menus/LlamaStatus.qml` — copy those
back over the current ones to restore the two-engine bar/menu.

## 6. Docs (optional, cosmetic)

The removal also took the mentions out of `docs/flake.md`, `docs/home.md`,
`docs/nixos.md`, `docs/services.md` (the `127.0.0.1:11435` port row) and the
repo `AGENTS.md` map. Re-add them when restoring so the docs stay true.
