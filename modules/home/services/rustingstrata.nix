# RustingStrata is a server with its own chat page, so it runs as a user
# service and the run menu only opens the page. nothing is loaded at start:
# rustingstrata-router.toml names the models that opencode and the page pick
# from, with the settings each load gets. the 1.5 GiB vram margin there is
# headroom the desktop can grow into, not a reservation
{ pkgs, ... }:

{
  # the router file the service reads; home-manager links it into the data
  # folder (XDG_DATA_HOME is unset, so ~/.local/share)
  xdg.dataFile."rusting_strata/router.toml".source = ./rustingstrata-router.toml;

  systemd.user.services.rustingstrata = {
    Unit = {
      Description = "RustingStrata, the pure-rust engine for moe models";
    };

    Service = {
      ExecStart = "${pkgs.rustingstrata}/bin/rustingstrata serve --gpu --addr 127.0.0.1:11435 --models-dir /var/lib/models --router %h/.local/share/rusting_strata/router.toml";
      # its own updater refuses a store path; the flake input is the update
      # path, so the release notice would only be noise in the journal
      Environment = [ "STRATA_NO_UPDATE_CHECK=1" ];
      Restart = "on-failure";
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
