# gtk: the flat theme of the desktop and the settings X11 gtk apps read.
# the css comes from the theme bundle in modules/nixos/appearance; the
# theme directory is always named "flat"
{ config, pkgs, ... }:

let
  cfg = config.dotfiles.appearance;
in
{
  # icon theme for gtk and qt, gold folders like gruvbox yellow
  environment.systemPackages = [
    (pkgs.gruvbox-plus-icons.override { folder-color = "gold"; })
  ];

  environment.etc = {
    # gtk reads settings.ini from /etc/xdg on its own; on wayland it takes
    # these values from dconf instead (modules/nixos/hyprland)
    "xdg/gtk-3.0/settings.ini".text = ''
      [Settings]
      gtk-theme-name=flat
      gtk-icon-theme-name=Gruvbox-Plus-Dark
      gtk-font-name=${cfg.font.family} 10
    '';
    # thunar defaults: list view, small icons
    "xdg/xfce4/xfconf/xfce-perchannel-xml/thunar.xml".source = ./xfconf/thunar.xml;
  };

  # gtk looks the theme up by name in ~/.local/share/themes
  systemd.user.tmpfiles.rules = [
    "d %h/.local/share/themes - - - -"
    "L+ %h/.local/share/themes/flat - - - - ${cfg.bundle}/gtk"
  ];
}
