{ pkgs, ... }:

let
  # hyprland's quickshell asks while it runs (hypr-pinentry, from
  # modules/nixos/hyprland), the terminal otherwise. a full path, gpg-agent's
  # PATH may not have it
  pinentry = pkgs.writeShellScriptBin "pinentry" ''
    hypr=/run/current-system/sw/bin/hypr-pinentry
    if [ -x "$hypr" ] && "$hypr" --check; then
      exec "$hypr" "$@"
    fi
    # services (pass-secret-service, timers) start before the compositor and
    # have no terminal; their GPG_TTY may be a vt the user cannot open, so ask
    # on the display before falling back to curses
    if [ -n "''${DISPLAY:-}" ]; then
      exec ${pkgs.pinentry-gnome3}/bin/pinentry-gnome3 "$@"
    fi
    exec ${pkgs.pinentry-curses}/bin/pinentry-curses "$@"
  '';
in
{
  programs.gpg.enable = true;

  services.gpg-agent = {
    enable = true;
    # the key unlocks pass, gh's keyring and git-crypt; a 60s cache made
    # lazygit and friends ask on almost every entry. keep it for a work
    # session (8h idle, 12h hard cap) in agent memory, not on disk
    defaultCacheTtl = 28800;
    maxCacheTtl = 43200;
    pinentry.package = pinentry;
  };

  # gpg-agent starts before hyprland, so it does not inherit the session
  # display: pinentry could not find quickshell (needs WAYLAND_DISPLAY) and
  # the graphical fallback had no DISPLAY to open on
  systemd.user.services.gpg-agent.Service.Environment = [
    "WAYLAND_DISPLAY=wayland-1"
    "DISPLAY=:0"
  ];
}
