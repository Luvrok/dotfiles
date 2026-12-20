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
          rev = "858d35e655d4d8d713441fa0f74b8e82247d833f";
          hash = "sha256-bENRAH42D9fC0oase5pysQNwjUdO8yCbCytdiiylZ6g=";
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
