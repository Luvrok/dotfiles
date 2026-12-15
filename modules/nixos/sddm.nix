{
  pkgs,
  config,
  lib,
  username,
  ...
}:
let
  look = config.dotfiles.appearance;
  home = config.users.users.${username}.home;
  lookState = "${home}/.local/state";

  themeVars = look.colors // {
    font = look.font.family;
    name = look.info.name;
    mode = look.info.mode;
  };
  themeQml = pkgs.writeText "Theme.qml" (
    builtins.replaceStrings (map (k: "@${k}@") (builtins.attrNames themeVars)) (map (
      k: themeVars.${k}
    ) (builtins.attrNames themeVars)) (builtins.readFile ./sddm/theme/Theme.qml)
  );

  sddmTheme = pkgs.runCommandLocal "quickshell-sddm-theme" { } ''
    d=$out/share/sddm/themes/quickshell
    mkdir -p $d/configs
    cp -r ${./sddm/theme}/. $d/
    chmod -R u+w $d
    cp ${themeQml} $d/Theme.qml
    cp ${./sddm/theme}/Theme.qml $d/Theme.template.qml
    cp ${./appearance/wallpaper.jpg} $d/wallpaper.jpg
  '';

  defaultThemeJson = lib.escapeShellArg "${look.bundle}/theme.json";
  defaultFontJson = lib.escapeShellArg "${look.fontBundle}/font.json";
  userThemeJson = lib.escapeShellArg "${lookState}/hypr-theme/theme.json";
  userFontJson = lib.escapeShellArg "${lookState}/hypr-font/font.json";

  sddmLookSync = pkgs.writeShellApplication {
    name = "sddm-look-sync";
    runtimeInputs = with pkgs; [
      coreutils
      gnused
      jq
    ];
    text = ''
      theme_json=${userThemeJson}
      font_json=${userFontJson}
      [ -r "$theme_json" ] || theme_json=${defaultThemeJson}
      [ -r "$font_json" ] || font_json=${defaultFontJson}

      font="$(jq -r '.font // empty' "$font_json")"
      if [ -z "$font" ]; then
        font=${lib.escapeShellArg look.font.family}
      fi

      dst=/run/sddm-look/themes/quickshell
      install -d -m 0755 /run/sddm-look "$dst"
      cp -r --no-preserve=mode ${sddmTheme}/share/sddm/themes/quickshell/. "$dst"/
      chmod -R u+w "$dst"

      args=()
      while IFS=$'\t' read -r key value; do
        args+=(-e "s|@''${key}@|''${value}|g")
      done < <(jq -r '[{key:"name", value:.name}, {key:"mode", value:.mode}] + (.palette | to_entries) | .[] | [.key, .value] | @tsv' "$theme_json")
      args+=(-e "s|@font@|''${font}|g")

      sed "''${args[@]}" "$dst/Theme.template.qml" > "$dst/Theme.qml.tmp"
      mv "$dst/Theme.qml.tmp" "$dst/Theme.qml"
    '';
  };
in
{
  environment.systemPackages = [ sddmTheme ];

  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
    package = pkgs.kdePackages.sddm;
    theme = "quickshell";
    extraPackages = with pkgs.kdePackages; [ qtsvg ];
    settings.Theme.ThemeDir = "/run/sddm-look/themes";
  };

  # weston only picks up input devices udev has finished with; give udev a
  # few quick checks to tag a keyboard, then start anyway so a missing or
  # unplugged keyboard does not block the greeter
  systemd.services.display-manager.preStart = ''
    found=0
    for _ in ${pkgs.coreutils}/bin/seq 1 3; do
      for k in /dev/input/by-path/*-event-kbd; do
        [ -e "$k" ] || continue
        if ${config.systemd.package}/bin/udevadm info --query=property "$k" 2>/dev/null \
          | ${pkgs.gnugrep}/bin/grep -q '^ID_INPUT_KEYBOARD=1$'; then
          found=1
          break
        fi
      done
      [ "$found" = 1 ] && break
      ${pkgs.coreutils}/bin/sleep 0.2
    done
    ${sddmLookSync}/bin/sddm-look-sync
  '';

  # every switch refreshes /run/sddm-look: a new theme package does not touch
  # the user's cache json, so the path unit alone would leave the greeter on
  # the previous copy after a switch
  system.activationScripts.sddmLookSync = {
    text = ''
      ${sddmLookSync}/bin/sddm-look-sync
    '';
  };

  # refresh /run/sddm-look when the theme or font menu picks another look,
  # so the next greeter (logout) already shows it
  systemd.services.sddm-look-sync = {
    description = "Sync the desktop look for SDDM";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${sddmLookSync}/bin/sddm-look-sync";
    };
  };

  systemd.paths.sddm-look-sync = {
    wantedBy = [ "multi-user.target" ];
    pathConfig.PathChanged = [
      "${home}/.cache/hypr-theme/theme.json"
      "${home}/.cache/hypr-font/font.json"
    ];
  };
}
