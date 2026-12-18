# the fixed look of the desktop: gruvbox dark and JetBrains Mono Nerd Font.
# the palette lives here once and the module builds one bundle with every
# generated file: gtk css, qt6ct conf/colors/qss, kitty colors, zathura,
# hyprlock, the x resources, the yazi flavor and the quickshell theme tokens.
# every app points straight at that store path; there are no other themes and
# nothing switches at runtime
{
  config,
  lib,
  pkgs,
  ...
}:

let
  font = "JetBrainsMono Nerd Font";
  palette = {
    bg = "#171717";
    bg1 = "#1f1f1f";
    bg2 = "#262626";
    bg3 = "#3a3a3a";
    border = "#3c3836";
    fg = "#ebdbb2";
    fg2 = "#a89984";
    gray = "#665c54";
    dim = "#928374";
    sel = "#d65d0e";
    selFg = "#fbf1c7";
    red = "#cc241d";
    orange = "#fe8019";
    yellow = "#d79921";
    yellow2 = "#b57614";
    green = "#98971a";
    blue = "#458588";
    purple = "#d3869b";
    aqua = "#689d6a";
    warn = "#d79921";
    danger = "#d86d58";
  };

  # hex color without the hash, for the configs that want rgb(123456)
  rgb = lib.removePrefix "#";

  vars = palette // {
    inherit font;
    font-size = "14";
    wallpaper = "${./wallpaper.jpg}";
    sel-rgb = rgb palette.sel;
    fg-rgb = rgb palette.fg;
    bg-rgb = rgb palette.bg;
  };

  # @bg@ and friends in a template. plain string replacement: a file uses
  # what it needs, the rest of the palette is not an error
  fillWith =
    vars: src:
    pkgs.writeText (baseNameOf src) (
      builtins.replaceStrings (map (k: "@${k}@") (builtins.attrNames vars)) (map (k: vars.${k}) (
        builtins.attrNames vars
      )) (builtins.readFile src)
    );
  fill = fillWith vars;
  # hyprlock writes rgb(123456) and wants the bare hex
  fillHypr = fillWith (
    lib.mapAttrs (_: rgb) palette
    // {
      inherit font;
      wallpaper = "${./wallpaper.jpg}";
    }
  );

  bundle = pkgs.runCommandLocal "hypr-theme" { } ''
    mkdir -p $out/gtk/gtk-3.0 $out/qt6ct/colors $out/qt6ct/qss $out/yazi $out/zathura

    cp -r ${./templates/gtk-theme}/gtk-3.0/assets $out/gtk/gtk-3.0/assets
    install -m644 ${./templates/gtk-theme}/index.theme $out/gtk/index.theme
    install -m644 ${fill ./templates/gtk-theme/gtk-3.0/gtk.css} $out/gtk/gtk-3.0/gtk.css

    install -m644 ${fill ./templates/qt-colors.conf} $out/qt6ct/colors/theme.conf
    install -m644 ${fill ./templates/qss.qss} $out/qt6ct/qss/style.qss

    install -m644 ${fill ./templates/zathurarc} $out/zathura/zathurarc
    install -m644 ${fill ./templates/yazi-flavor.toml} $out/yazi/flavor.toml
    install -m644 ${fill ./templates/xresources} $out/xresources
    install -m644 ${fillHypr ./templates/hyprlock.conf} $out/hyprlock.conf

    # kitty ships the ansi colors of gruvbox dark; the window colors come
    # from the palette
    cat ${pkgs.kitty-themes}/share/kitty-themes/themes/gruvbox-dark.conf > $out/kitty.conf
    cat >> $out/kitty.conf <<EOF
    background ${palette.bg}
    foreground ${palette.fg}
    cursor ${palette.fg}
    cursor_text_color ${palette.bg}
    EOF

    cat > $out/qt6ct/qt6ct.conf <<EOF
    [Appearance]
    style=Fusion
    custom_palette=true
    color_scheme_path=$out/qt6ct/colors/theme.conf
    icon_theme=Gruvbox-Plus-Dark
    standard_dialogs=xdgdesktopportal
    [Fonts]
    fixed="${font},10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    general="${font},10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    [Interface]
    stylesheets=$out/qt6ct/qss/style.qss
    toolbutton_style=1
    menus_have_icons=false
    EOF
  '';
in
{
  options.dotfiles.appearance = {
    colors = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      readOnly = true;
      description = "the gruvbox dark palette the whole desktop reads";
    };

    font.family = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      description = "the one font family of the desktop";
    };

    bundle = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      description = "the store directory with every generated look file";
    };
  };

  config = {
    dotfiles.appearance = {
      colors = palette;
      font.family = font;
      bundle = "${bundle}";
    };

    # the files that are not read from a directory: the x resources
    # (nsxiv, xrdb at session start) and zathura's conf
    systemd.user.tmpfiles.rules = [
      "L+ %h/.Xresources - - - - ${bundle}/xresources"
      "d %h/.config/zathura - - - -"
      "L+ %h/.config/zathura/zathurarc - - - - ${bundle}/zathura/zathurarc"
    ];
  };
}
