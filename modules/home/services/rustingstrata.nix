# RustingStrata is a server with its own chat page, so it runs as a user
# service and the run menu only opens the page. nothing is loaded at start:
# the page picks a model, and it is freed after ten idle minutes (the same
# window llama-swap uses), so the two engines do not sit on the vram together
{ pkgs, ... }:

{
  systemd.user.services.rustingstrata = {
    Unit = {
      Description = "RustingStrata, the pure-rust engine for moe models";
    };

    Service = {
      ExecStart = "${pkgs.rustingstrata}/bin/rustingstrata serve --gpu --addr 127.0.0.1:11435 --ctx 131072 --chunk 2048 --vram-margin 3072 --alias strata --auto-unload 600";
      # its own updater refuses a store path; the flake input is the update
      # path, so the release notice would only be noise in the journal
      Environment = [ "STRATA_NO_UPDATE_CHECK=1" ];
      Restart = "on-failure";
      RestartSec = 2;
    };

    Install.WantedBy = [ "default.target" ];
  };
}
