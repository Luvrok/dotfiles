{ ... }:

{
  # installs qt5ct and qt6ct, sets QT_QPA_PLATFORMTHEME=qt5ct and the plugin path,
  # qt6ct answers to qt5ct too, so qt5 and qt6 apps both get the theme
  qt = {
    enable = true;
    platformTheme = "qt5ct";
  };

  # the arrows the stylesheet draws. the palette, the font and the stylesheet
  # path live in the theme bundle (modules/nixos/appearance)
  environment.etc."xdg/qt6ct/qss".source = ./qt6ct/qss;

  # qt5ct and qt6ct only read ~/.config, so link the conf there. the conf
  # comes from the state link, so a theme switch changes it for the next app
  # (qt reads its palette once, at start)
  systemd.user.tmpfiles.rules = [
    "d %h/.config/qt6ct - - - -"
    "d %h/.config/qt5ct - - - -"
    "L+ %h/.config/qt6ct/qt6ct.conf - - - - %h/.local/state/hypr-theme/qt6ct/qt6ct.conf"
    "L+ %h/.config/qt5ct/qt5ct.conf - - - - %h/.local/state/hypr-theme/qt6ct/qt6ct.conf"
  ];
}
