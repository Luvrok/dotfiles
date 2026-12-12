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

    # a pick from the theme and font menus lives in the state links. the
    # activation service also runs at boot, so it must not overwrite it: the
    # configured default goes in when there is no pick, when the pick is the
    # previous default, or when the default itself changed. the -configured
    # files remember the default of the last activation.
    theme_now="$(cat "$HOME/.local/state/hypr-theme/name" 2>/dev/null || true)"
    theme_was="$(cat "$HOME/.local/state/hypr-theme-configured" 2>/dev/null || true)"
    if [ -z "$theme_now" ] || [ "$theme_now" = "$theme_was" ] || [ "$theme_was" != "${appearance.info.name}" ]; then
      run ln -sfn "${appearance.bundle}" "$HOME/.local/state/hypr-theme"
      run rm -f "$HOME/.cache/hypr-theme/theme.json"
      run cat "${appearance.bundle}/theme.json" > "$HOME/.cache/hypr-theme/theme.json"
    else
      # a pick: the link is the truth, the cache is only its copy
      run rm -f "$HOME/.cache/hypr-theme/theme.json"
      run cat "$HOME/.local/state/hypr-theme/theme.json" > "$HOME/.cache/hypr-theme/theme.json"
    fi
    printf '%s\n' "${appearance.info.name}" | run tee "$HOME/.local/state/hypr-theme-configured" >/dev/null

    font_now="$(cat "$HOME/.local/state/hypr-font/name" 2>/dev/null || true)"
    font_was="$(cat "$HOME/.local/state/hypr-font-configured" 2>/dev/null || true)"
    if [ -z "$font_now" ] || [ "$font_now" = "$font_was" ] || [ "$font_was" != "${appearance.font.family}" ]; then
      # quoted: a family name has spaces in it
      run ln -sfn "${appearance.fontBundle}" "$HOME/.local/state/hypr-font"
      run rm -f "$HOME/.cache/hypr-font/font.json"
      run cat "${appearance.fontBundle}/font.json" > "$HOME/.cache/hypr-font/font.json"
    else
      run rm -f "$HOME/.cache/hypr-font/font.json"
      run cat "$HOME/.local/state/hypr-font/font.json" > "$HOME/.cache/hypr-font/font.json"
    fi
    printf '%s\n' "${appearance.font.family}" | run tee "$HOME/.local/state/hypr-font-configured" >/dev/null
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
