{
  appearance,
  lib,
  pkgs,
  username,
  ...
}:

{
  programs.home-manager.enable = true;

  imports = [
    ./options.nix
    ./packages.nix
    ./services
    ./programs
  ];

  local.desktop.enable = true;

  home.stateVersion = "26.05";
  home.username = "${username}";
  home.homeDirectory = "/home/${username}";

  home.file.".local/share/v2rayN/bin/xray/xray".source = "${pkgs.xray}/bin/xray";
  home.file.".local/share/v2rayN/bin/sing_box/sing-box".source = "${pkgs.sing-box}/bin/sing-box";

  # every themed file goes through ~/.local/state/hypr-theme
  # (modules/nixos/appearance). a switch puts the configured theme there;
  # theme-apply repoints the same link at runtime
  home.activation.hyprTheme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -p "$HOME/.local/state" "$HOME/.cache/hypr-theme" "$HOME/.cache/hypr-font"
    run ln -sfn "${appearance.bundle}" "$HOME/.local/state/hypr-theme"
    # quoted: a family name has spaces in it
    run ln -sfn "${appearance.fontBundle}" "$HOME/.local/state/hypr-font"
    # a store file copied with cp stays 0444 and the next activation could
    # not overwrite it (that failed the whole home-manager activation once).
    # cat writes the file the user owns, every time
    run rm -f "$HOME/.cache/hypr-theme/theme.json"
    run cat "${appearance.bundle}/theme.json" > "$HOME/.cache/hypr-theme/theme.json"
    run rm -f "$HOME/.cache/hypr-font/font.json"
    run cat "${appearance.fontBundle}/font.json" > "$HOME/.cache/hypr-font/font.json"
  '';

  home.pointerCursor = {
    enable = true;
    name = "Vanilla-DMZ";
    package = pkgs.vanilla-dmz;
    size = 32;
  };

  home.file.".local/bin" = {
    source = ./local/sh;
    recursive = true;
    executable = true;
  };

  home.file.".local/media" = {
    source = ./local/media;
    recursive = true;
    executable = true;
  };

  home.file.".config/.asoundrc".source = ./local/asoundrc;

  # the terminal file chooser portal: it only looks in $XDG_CONFIG_HOME, not
  # /etc/xdg, so the config has to be a user file (it says "no config file
  # found, using the default" otherwise). One picker runs at a time and the
  # backend waits for it, so a picker that never closes blocks every file
  # dialog in every app.
  xdg.configFile."xdg-desktop-portal-termfilechooser/config".text = ''
    [filechooser]
    cmd=${pkgs.xdg-desktop-portal-termfilechooser}/share/xdg-desktop-portal-termfilechooser/yazi-wrapper.sh
    env=TERMCMD=kitty --title termfilechooser --class filechooser
  '';
}
