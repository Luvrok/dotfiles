{ pkgs, inputs, ... }:
let
  mpv = ./mpv/mpv.conf;
  input = ./mpv/input.conf;
in
{
  imports = [
    ./extraShell.nix
  ];

  nixpkgs.overlays = [
    (self: super: {
      mpv-config = super.stdenvNoCC.mkDerivation {
        pname = "mpv-config";
        version = "fork-pinned-26.10.2026";
        src = super.fetchFromGitHub {
          owner = "Luvrok";
          repo = "mpv-config";
          rev = "e2d6591a999249fc7525856e1ff8fab2b2babf00";
          hash = "sha256-4kbr1R6+nf1gfzwUEWth7tsQWF0c7Mpk6NiALhoCqFs=";
        };
        # the fork has no mpv.conf and input.conf, they're ./mpv
        installPhase = ''
          set -euo pipefail

          mkdir -p "$out"
          cp -r "$src/portable_config/"* "$out/"

          install -Dm644 ${mpv} "$out/mpv.conf"
          install -Dm644 ${input} "$out/input.conf"

          substituteInPlace "$out/script-opts/memo.conf" \
            --replace '~~/script-opts/memo-history.log' '~/.local/state/mpv/memo-history.log'
        '';
      };

      # config.def.h from upstream v34; only the image-mode keys differ:
      # h/l/j/k and the arrows change image, Shift+arrow pans
      nsxiv = super.nsxiv.override {
        conf = builtins.readFile ./nsxiv/config.def.h;
      };
    })
    # inputs.lazygit.overlays.default
    # temporarily off: lazygit master needs go >= 1.26.7 and the flake builds
    # it with go 1.26.5, so the system build fails. nixpkgs' release does
    # build; put the overlay back when the flake's snapshot has a newer go
  ];
}
