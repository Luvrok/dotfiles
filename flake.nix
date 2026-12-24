{
  description = "Luvrok's nixos configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # the desktop's own snapshot. hyprland and quickshell are pre-1.0 and
    # move fast: a nixpkgs update must not move them. this is the rev the
    # desktop was tested on, not a random commit. a rev never moves, so a
    # plain `nix flake update` leaves it alone: to bump it, put the rev of a
    # newer nixpkgs here, rebuild, test the session, and roll back to the
    # previous generation if it's worse
    nixpkgs-hypr.url = "github:nixos/nixpkgs/d4f25a3e562008648d45bcf2d70bcc7422cad84e";

    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    zapret-discord-youtube.url = "github:kartavkun/zapret-discord-youtube";
    lazygit.url = "github:jesseduffield/lazygit";

    # xray gets its own snapshot: `nix flake update xray`
    xray.url = "github:nixos/nixpkgs/nixos-unstable";

    # the news collector, services.dispatch (Luvrok/newsfeed). disabled; the
    # host config and nginx vhost live in the repo's deploy/ directory
    dispatch.url = "github:Luvrok/newsfeed";
    dispatch.inputs.nixpkgs.follows = "nixpkgs";

    # the chair rental bot, services.chair-rental-bot
    # (Luvrok/chair-rental-bot). the repository is private, so ssh
    chair-rental-bot.url = "git+ssh://git@github.com/Luvrok/chair-rental-bot.git";
    chair-rental-bot.inputs.nixpkgs.follows = "nixpkgs";

    # llama.cpp comes from its own git, so a model or a fix does not wait
    # for a nixpkgs release. bump with `nix flake update llama-src`;
    # nixpkgs-llama-cpp still provides the dependencies and llama-swap
    llama-src = {
      url = "github:ggml-org/llama.cpp";
      flake = false;
    };

    # the local ai stack moves as one: llama.cpp and the proxy that parses
    # its flags share a snapshot, so `nix flake update nixpkgs` never moves
    # them. bump with `nix flake update nixpkgs-llama-cpp`; only a bare
    # `nix flake update` takes every input at once
    nixpkgs-llama-cpp.url = "github:nixos/nixpkgs/nixos-unstable";

    # stable-diffusion.cpp builds its own ggml, so it gets its own snapshot
    # too: `nix flake update nixpkgs-sd`. no shared nixpkgs-ai
    nixpkgs-sd.url = "github:nixos/nixpkgs/nixos-unstable";

    # RustingStrata, the pure-rust engine for moe models that do not fit in
    # vram (RustingStudio/RustingStrata). no flake upstream, so the source is
    # an input and modules/nixos/desktop/rustingstrata.nix builds it; bump
    # with `nix flake update rustingstrata-src`
    rustingstrata-src = {
      url = "github:RustingStudio/RustingStrata";
      flake = false;
    };

    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    textfoxy.url = "github:Luvrok/textfoxy";
    voidsddm.url = "github:Luvrok/VoidSDDM";
    voidsddm.flake = false;

    # kodi, its library and the downloads for it: services.kodi
    # (Luvrok/kodi). kodi's own nixpkgs and add-ons are pinned there, no
    # follows: kodi builds from source with a patch, its pin keeps that rare
    kodi.url = "git+https://github.com/Luvrok/kodi?shallow=1";

    # opencode is the local agent zone. opencode gets its own nixpkgs
    # snapshot so it does not wait for the system nixpkgs; bump it with
    # `nix flake update opencode`. master, not nixos-unstable: only opencode
    # and opencode-desktop are taken from it and the channel lags behind merges
    opencode.url = "github:nixos/nixpkgs/master";

    # the token usage dashboard for opencode and pi (Luvrok/ccusage-dashboard).
    # its home-manager module is a user service in modules/home/services
    ccusage-dashboard.url = "github:Luvrok/ccusage-dashboard";
    ccusage-dashboard.inputs.nixpkgs.follows = "nixpkgs";

    # the voice assistant, services.jarvis (Luvrok/jarvis). its menu and
    # bar icon are in modules/nixos/hyprland/quickshell. off for now: the
    # input, its module import and the host settings are commented out
    # jarvis.url = "git+https://github.com/Luvrok/jarvis?shallow=1";
    # jarvis.inputs.nixpkgs.follows = "nixpkgs";

  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-hypr,
      nixpkgs-llama-cpp,
      llama-src,
      nixpkgs-sd,
      rustingstrata-src,
      home-manager,
      disko,
      sops-nix,
      zapret-discord-youtube,
      xray,
      opencode,
      ...
    }@inputs:
    let
      system = "x86_64-linux";

      # xray is the one package that needs a newer nixpkgs than the system's
      xrayPkgs = import xray {
        inherit system;
        config.allowUnfree = true;
      };

      # opencode and opencode-desktop from their own snapshot, see the input
      opencodePkgs = import opencode {
        inherit system;
        config.allowUnfree = true;
      };

      # llama.cpp, its rocm/vulkan builds and llama-swap from one snapshot:
      # a flag the config passes is parsed by the same version that defines it
      llamaPkgs = import nixpkgs-llama-cpp {
        inherit system;
        config.allowUnfree = true;
      };

      # the engine from llama-src, packaged by upstream's own nix file with
      # this snapshot's dependencies: no second nixpkgs and no npm hash, the
      # web ui is off. rocm targets gfx1101 only, the full clr list takes
      # far longer to compile
      llama-cpp-src = llamaPkgs.callPackage "${llama-src}/.devops/nix/package.nix" {
        useWebUi = false;
      };
      llama-cpp-vulkan = llama-cpp-src.override { useVulkan = true; };
      llama-cpp-rocm = llama-cpp-src.override {
        useRocm = true;
        rocmGpuTargets = "gfx1101";
      };

      # stable-diffusion.cpp and nothing else
      sdPkgs = import nixpkgs-sd {
        inherit system;
        config.allowUnfree = true;
      };

      pkgs = import nixpkgs {
        inherit system;
        config = {
          allowBroken = false;
          allowUnfree = true;
          allowInsecure = false;
        };
        overlays = [
          (
            final: prev:
            let
              craftApps = import ./modules/nixos/desktop/craft-apps.nix { pkgs = prev; };
            in
            {
              # the StoryTold apps come from their upstream AppImages, no
              # rust build and no test suite. versions and hashes live in
              # craft-apps.nix
              inherit (craftApps)
                photocraft
                vectorcraft
                wordcraft
                gridcraft
                pdfcraft
                deckcraft
                soundcraft
                effectcraft
                figcraft
                filmcraft
                ;
              inherit (xrayPkgs) xray;
              inherit (opencodePkgs) opencode;
              # nixpkgs builds opencode-desktop without the browser engine
              # sha256 trust pins (option_env! in browser-pane), so on linux
              # configured() is false and the browser stays unsupported.
              # hashes are engine 158.0.7-76; bump them with the opencode version
              opencode-desktop = opencodePkgs.opencode-desktop.overrideAttrs (old: {
                env = old.env // {
                  OPENCODE_BROWSER_ENGINE_TRUST = "sha256:6105ec8794f4f1d6c1646642d737b054f9a3b420ad5b4ca73c4c6e343fa4ef6d";
                  OPENCODE_BROWSER_CEF_TRUST = "sha256:ee19d19d4f5c6d23def5fd7f10172f4717e8cbbd84196ebdc5eaba1ddf1af5b1";
                };
              });
              inherit llama-cpp-vulkan llama-cpp-rocm;
              inherit (llamaPkgs) llama-swap;
              stable-diffusion-cpp = sdPkgs.stable-diffusion-cpp.override { vulkanSupport = true; };

              # libsecret with gnutls sends a 129-byte DH public value (leading
              # zero byte) and gopass 1.17 rejects it; accept and normalize it
              gopass = prev.gopass.overrideAttrs (old: {
                patches = (old.patches or [ ]) ++ [ ./modules/home/programs/gopass-dh-leading-zero.patch ];
              });

              # the moe engine, built from its input's own Cargo.lock: no
              # version or hash to touch on a bump
              rustingstrata = final.callPackage ./modules/nixos/desktop/rustingstrata.nix {
                src = rustingstrata-src;
              };
            }
          )
        ];
      };

      # the compositor and the shell, from their own snapshot (see the input)
      pkgs-hypr = import nixpkgs-hypr {
        inherit system;
        config = {
          allowUnfree = true;
        };
        overlays = [
          # quickshell 0.3.2 drops the level of a mono source: its peak
          # stream is stereo, the node's channels are one, and it treats
          # that as an error. the mic's bar in the audio menu works with it
          (final: prev: {
            quickshell = prev.quickshell.overrideAttrs (old: {
              patches = (old.patches or [ ]) ++ [ ./modules/nixos/hyprland/quickshell-peak-mono.patch ];
            });
          })
        ];
      };

      make_hm =
        username:
        { config, ... }:
        {
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            backupFileExtension = "backup";
            users.${username} = {
              imports = [ "${self}/modules/home" ];
            };
            extraSpecialArgs = {
              inherit username inputs system;
              inherit (config) videoDrivers fontSize;
              appearance = config.dotfiles.appearance;
            };
          };
        };

      # root's home on the servers: zsh and the neovim config from the same
      # modules the desktops use. no videoDrivers or fontSize here
      hm_root = {
        home-manager = {
          useGlobalPkgs = true;
          useUserPackages = true;
          backupFileExtension = "backup";
          users.root.imports = [ "${self}/modules/home/server.nix" ];
        };
      };
    in
    {
      # bump the storytold AppImages to their latest releases:
      # nix run .#update-craft-apps
      apps.${system}.update-craft-apps = {
        type = "app";
        program = "${
          pkgs.writeShellApplication {
            name = "update-craft-apps";
            runtimeInputs = with pkgs; [
              curl
              jq
              nix
              perl
            ];
            text = builtins.readFile ./modules/nixos/desktop/update-craft-apps.sh;
          }
        }/bin/update-craft-apps";
      };

      # the engines alone can be built and tested before a switch:
      # `nix build .#llama-cpp-rocm`, `.#llama-cpp-vulkan` or `.#rustingstrata`
      packages.${system} = {
        inherit llama-cpp-vulkan llama-cpp-rocm;
        inherit (pkgs) rustingstrata;
      };

      nixosConfigurations.barnard = nixpkgs.lib.nixosSystem {
        inherit pkgs;
        specialArgs = {
          username = "barnard";
          inherit inputs system pkgs-hypr;
        };
        modules = [
          ./modules/nixos
          ./modules/nixos/desktop
          ./modules/nixos/hardware/amd.nix
          ./hosts/barnard/hardware-configuration.nix
          ./hosts/barnard

          sops-nix.nixosModules.sops

          zapret-discord-youtube.nixosModules.withTestTools
          {
            services.zapret-discord-youtube = {
              enable = true;
              # ALT12 has no dedicated Googlevideo profile: Youtube keeps the
              # zapret1 hostfakesplit with host=www.google.com.
              configName = "general (ALT12)";
              youtubeWs = "disabled";
              ipv6 = false;
            };
          }

          home-manager.nixosModules.home-manager
          (make_hm "barnard")
          (
            { pkgs, ... }:
            {
              boot.kernelPackages = pkgs.linuxPackages_7_3;
            }
          )
        ];
      };

      nixosConfigurations.dash = nixpkgs.lib.nixosSystem {
        inherit pkgs;
        specialArgs = {
          username = "dash";
          inherit inputs system pkgs-hypr;
        };
        modules = [
          ./modules/nixos
          ./modules/nixos/desktop
          ./modules/nixos/hardware/nvidia.nix
          ./hosts/dash/hardware-configuration.nix
          ./hosts/dash

          zapret-discord-youtube.nixosModules.default
          {
            services.zapret-discord-youtube = {
              enable = true;
              configName = "general(ALT)";
            };
          }

          home-manager.nixosModules.home-manager
          (make_hm "dash")
          (
            { pkgs, ... }:
            {
              boot.kernelPackages = pkgs.linuxPackages_6_12;
            }
          )
        ];
      };

      nixosConfigurations."kessel" = nixpkgs.lib.nixosSystem {
        inherit pkgs;
        specialArgs = {
          username = "kessel";
        };
        modules = [
          disko.nixosModules.disko
          sops-nix.nixosModules.sops
          ./modules/nixos
          ./hosts/kessel
          ./hosts/kessel/disk-config.nix

          home-manager.nixosModules.home-manager
          hm_root
        ];
      };

      nixosConfigurations."mos-eisley" = nixpkgs.lib.nixosSystem {
        inherit pkgs;
        specialArgs = {
          username = "mos-eisley";
        };
        modules = [
          sops-nix.nixosModules.sops
          disko.nixosModules.disko
          ./modules/nixos
          ./hosts/mos-eisley
          ./hosts/mos-eisley/disk-config.nix

          home-manager.nixosModules.home-manager
          hm_root
        ];
      };

      nixosConfigurations."jedha" = nixpkgs.lib.nixosSystem {
        inherit pkgs;
        specialArgs = {
          username = "jedha";
          inherit inputs;
        };
        modules = [
          disko.nixosModules.disko
          sops-nix.nixosModules.sops
          zapret-discord-youtube.nixosModules.withTestTools
          {
            services.zapret-discord-youtube = {
              enable = true;
              # ALT12 has no dedicated Googlevideo profile: Youtube keeps the
              # zapret1 hostfakesplit with host=www.google.com.
              configName = "general (ALT12)";
              youtubeWs = "disabled";
              ipv6 = false;
            };
          }
          ./modules/nixos
          ./hosts/jedha

          home-manager.nixosModules.home-manager
          hm_root
        ];
      };
    };
}
