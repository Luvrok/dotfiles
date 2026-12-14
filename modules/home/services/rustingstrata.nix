# RustingStrata is a server with its own chat page, so it runs as a user
# service and the run menu only opens the page. nothing is loaded at start:
# rustingstrata-router.toml names the models that opencode and the page pick
# from, with the settings each load gets. the 1.5 GiB vram margin there is
# headroom the desktop can grow into, not a reservation
{
  pkgs,
  lib,
  osConfig,
  ...
}:

# the router names absolute files under /var/lib/models, and the engine
# resolves every one of them before it listens: on a host without that
# collection it would exit and restart forever
lib.mkIf (osConfig.dotfiles.rustingstrata.enable or false) {
  # the router file the service reads; home-manager links it into the data
  # folder (XDG_DATA_HOME is unset, so ~/.local/share). the engine reads it
  # once at start, so a changed file restarts the unit
  xdg.dataFile."rusting_strata/router.toml" = {
    source = ./rustingstrata-router.toml;
    onChange = "${pkgs.systemd}/bin/systemctl --user restart rustingstrata.service";
  };

  systemd.user.services.rustingstrata = {
    Unit = {
      Description = "RustingStrata, the pure-rust engine for moe models";
    };

    Service = {
      # no --models-dir: the folder is offered to the chat page on top of the
      # router, so pointing it at /var/lib/models listed every gguf there,
      # llama-swap's included. the router is the whole list now
      ExecStart = "${pkgs.rustingstrata}/bin/rustingstrata serve --gpu --addr 127.0.0.1:11435 --router %h/.local/share/rusting_strata/router.toml";
      # its own updater refuses a store path; the flake input is the update
      # path, so the release notice would only be noise in the journal
      Environment = [ "STRATA_NO_UPDATE_CHECK=1" ];
      # a clean sigterm from the process menu would leave it down with
      # on-failure; the service holds no model until a request, so a restart
      # is cheap
      Restart = "always";
      RestartSec = 2;
      # the expert threads and the disk reads must not outrank the desktop:
      # the gpu has no such knob, but a compositor waiting on a cpu thread or
      # a page fault is what shows up as a stutter
      Nice = 10;
      IOSchedulingClass = "best-effort";
      IOSchedulingPriority = 7;
    };

    Install.WantedBy = [ "default.target" ];
  };
}
