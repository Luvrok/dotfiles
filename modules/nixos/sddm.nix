{
  pkgs,
  config,
  ...
}:
let
  look = config.dotfiles.appearance;

  themeVars = look.colors // {
    font = look.font.family;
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
    cp ${./appearance/wallpaper.jpg} $d/wallpaper.jpg
  '';
in
{
  environment.systemPackages = [ sddmTheme ];

  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
    package = pkgs.kdePackages.sddm;
    theme = "quickshell";
    extraPackages = with pkgs.kdePackages; [ qtsvg ];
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
  '';
}
