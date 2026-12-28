{
  pkgs,
  lib,
  config,
  username,
  ...
}:

let
  cfg = config.services.llama-swap;
  # everything here comes from the nixpkgs-llama-cpp snapshot (flake.nix), so
  # llama.cpp, its rocm build and llama-swap move together and never with
  # `nix flake update nixpkgs`. on barnard vulkan also sees the ryzen's igpu
  # (it works from system ram) and split the models onto it: llama-bench
  # gemma-26b tg 14 t/s on both, 129 on the rx 7800 xt alone (rocm: 85). so
  # the igpu is hidden from it, below
  nvidia = lib.elem "nvidia" config.services.xserver.videoDrivers;
  llama-cpp = pkgs.llama-cpp-vulkan;
  # vulkan build from the nixpkgs-sd snapshot (flake.nix); no gpu variant of
  # it in nixpkgs, hence the override there
  sd-cpp = pkgs.stable-diffusion-cpp;

  # kept as yaml for the anchors and macros. checked at build time, the way
  # the upstream module checks its generated config
  configFile =
    pkgs.runCommandLocal "llama-swap-config.yaml" { nativeBuildInputs = [ cfg.package ]; }
      ''
        llama-swap -validate -config ${./config.yaml}
        cp ${./config.yaml} $out
      '';
in
{
  environment.systemPackages = [ sd-cpp ];

  services.llama-swap = {
    enable = true;
    port = 11434;
  };

  systemd.services.llama-swap = {
    # the discrete gpu only, for llama-server and sd-server (both ggml):
    # vulkan and rocm see the igpu too. the nvidia host's order isn't
    # known, it keeps them all
    environment = lib.optionalAttrs (!nvidia) {
      GGML_VK_VISIBLE_DEVICES = "0";
      HIP_VISIBLE_DEVICES = "0";
    };

    path = [
      llama-cpp
      sd-cpp
    ];

    serviceConfig = {
      ExecStart = lib.mkForce (
        lib.escapeShellArgs [
          (lib.getExe cfg.package)
          "--listen=${cfg.listenAddress}:${toString cfg.port}"
          "--config=${configFile}"
        ]
      );

      SupplementaryGroups = [
        "render"
        "video"
      ];

      # llama-server runs as the desktop user so the quickshell menu can
      # read its /proc/<pid>/fdinfo (same uid): drm-total-vram is the exact
      # vram of the whole process, draft and mmproj included. the systemd
      # filesystem/process hardening stays, but the service now also gets
      # the user's supplementary groups (wheel, kvm, ...), not just
      # render/video as with a dynamic user: inherent to same-uid fdinfo.
      DynamicUser = lib.mkForce false;
      User = lib.mkForce username;
      Group = lib.mkForce "users";
      PrivateUsers = lib.mkForce false;
      # the old dynamic user cache was a symlink into /var/cache/private,
      # unreadable from the desktop user; a fixed path is owned by the user
      CacheDirectory = lib.mkForce "llama-swap-${username}";

      MemoryDenyWriteExecute = lib.mkForce false;
      MemorySwapMax = "0";
    };
  };
}
