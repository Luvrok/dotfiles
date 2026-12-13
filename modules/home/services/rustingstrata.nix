# RustingStrata is a server with its own chat page, so it runs as a user
# service and the run menu only opens the page. the qwen4 quant loads at
# start and stays: the page would otherwise ask for a load on every visit.
# the 3 GiB --vram-margin keeps the desktop, the browser and mpv out of its
# way; unload the model from the page (or POST /api/unload) before a game
{ pkgs, ... }:

{
  systemd.user.services.rustingstrata = {
    Unit = {
      Description = "RustingStrata, the pure-rust engine for moe models";
    };

    Service = {
      ExecStart = "${pkgs.rustingstrata}/bin/rustingstrata serve --gpu --addr 127.0.0.1:11435 --models-dir /var/lib/models --model /var/lib/models/qwen4-35b-a3b/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf --ctx 131072 --chunk 2048 --vram-margin 3072 --mtp 1 --alias strata --auto-unload 0";
      # its own updater refuses a store path; the flake input is the update
      # path, so the release notice would only be noise in the journal
      Environment = [ "STRATA_NO_UPDATE_CHECK=1" ];
      Restart = "on-failure";
      RestartSec = 2;
    };

    Install.WantedBy = [ "default.target" ];
  };
}
