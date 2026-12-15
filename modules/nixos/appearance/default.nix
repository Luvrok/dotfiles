# the look of the desktop: the font family and the theme, one place for the
# whole session. the files that used to hardcode a family or a hex read it
# from here: gtk, qt6ct, kitty, zathura, hyprlock, the x resources, the bar
# and the menus (quickshell), the hyprland borders, the sddm greeter.
# look-apply writes the runtime configs that need both picks (hyprlock and
# qt6ct) from the state links.
#
# the themes themselves are plain data in themes.nix. at build time the
# configured one becomes ~/.local/state/hypr-theme, and every app reads its
# colors through that link; the tools menu (mod+a, theme) runs theme-apply,
# which repoints the same link and refreshes what is already running, so a
# theme can be tried without a rebuild. a rebuild puts the configured theme
# back
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.dotfiles.appearance;
  themes = import ./themes.nix;
  current = themes.${cfg.theme};

  # hex color without the hash, for the configs that want rgb(123456)
  rgb = lib.removePrefix "#";

  # one directory per theme, ready to use: gtk theme, qt6ct, kitty colors,
  # zathura, hyprlock, xresources, the palette for quickshell
  mkTheme =
    name: theme:
    let
      c = theme.palette;
      # @bg@ and friends in a template. plain string replacement: a file uses
      # what it needs, the rest of the palette is not an error
      vars = c // {
        font = cfg.font.family;
        font-size = "14";
        sel-rgb = rgb c.sel;
        fg-rgb = rgb c.fg;
        bg-rgb = rgb c.bg;
      };
      fill =
        src:
        pkgs.writeText (baseNameOf src) (
          builtins.replaceStrings (map (k: "@${k}@") (builtins.attrNames vars)) (map (k: vars.${k}) (
            builtins.attrNames vars
          )) (builtins.readFile src)
        );
    in
    pkgs.runCommandLocal "hypr-theme-${name}" { } ''
      mkdir -p $out/gtk/gtk-3.0 $out/qt6ct/colors $out/qt6ct/qss $out/yazi $out/zathura

      cp -r ${./templates/gtk-theme}/gtk-3.0/assets $out/gtk/gtk-3.0/assets
      install -m644 ${./templates/gtk-theme}/index.theme $out/gtk/index.theme
      install -m644 ${fill ./templates/gtk-theme/gtk-3.0/gtk.css} $out/gtk/gtk-3.0/gtk.css

      install -m644 ${fill ./templates/qt-colors.conf} $out/qt6ct/colors/theme.conf
      install -m644 ${fill ./templates/qss.qss} $out/qt6ct/qss/style.qss

      install -m644 ${fill ./templates/zathurarc} $out/zathura/zathurarc
      install -m644 ${fill ./templates/yazi-flavor.toml} $out/yazi/flavor.toml
      install -m644 ${fill ./templates/yazi-yatline.lua} $out/yazi/yatline.lua
      install -m644 ${fill ./templates/xresources} $out/xresources

      # kitty ships the ansi colors for the themes it has, the window colors
      # come from the palette. a theme without a kitty file (cursor) gets the
      # whole 16-color set from the palette
      ${lib.optionalString (theme.kitty != null) ''
        cat ${pkgs.kitty-themes}/share/kitty-themes/themes/${theme.kitty}.conf > $out/kitty.conf
      ''}
      ${lib.optionalString (theme.kitty == null) ''
        cat > $out/kitty.conf <<EOF
        color0 ${c.bg3}
        color1 ${c.red}
        color2 ${c.green}
        color3 ${c.yellow}
        color4 ${c.blue}
        color5 ${c.purple}
        color6 ${c.aqua}
        color7 ${c.fg2}
        color8 ${c.gray}
        color9 ${c.red}
        color10 ${c.green}
        color11 ${c.yellow2}
        color12 ${c.blue}
        color13 ${c.purple}
        color14 ${c.aqua}
        color15 ${c.fg}
        selection_background ${c.sel}
        selection_foreground ${c.selFg}
        EOF
      ''}
      cat >> $out/kitty.conf <<EOF
      background ${c.bg}
      foreground ${c.fg}
      cursor ${c.fg}
      cursor_text_color ${c.bg}
      EOF

      cat > $out/qt6ct/qt6ct.conf <<EOF
      [Appearance]
      style=Fusion
      custom_palette=true
      color_scheme_path=$out/qt6ct/colors/theme.conf
      icon_theme=${if theme.mode == "dark" then "Gruvbox-Plus-Dark" else "Gruvbox-Plus-Light"}
      standard_dialogs=xdgdesktopportal
      [Fonts]
      fixed="${cfg.font.family},10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
      general="${cfg.font.family},10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
      [Interface]
      stylesheets=$out/qt6ct/qss/style.qss
      toolbutton_style=1
      menus_have_icons=false
      EOF

      printf '%s\n' '${name}' > $out/name
      printf '%s\n' '${theme.mode}' > $out/mode
      printf '%s\n' '${theme.nvim}' > $out/nvim
      printf '%s\n' '${rgb c.sel}' > $out/active
      printf '%s\n' '${rgb c.border}' > $out/inactive

      cp ${
        pkgs.writeText "theme.json" (
          builtins.toJSON {
            inherit name;
            inherit (theme) mode nvim;
            palette = c;
          }
        )
      } $out/theme.json
    '';

  # every theme in one directory: ${themesRoot}/${name} is the bundle, and
  # themes.json is the list the theme menu draws
  themesRoot = pkgs.linkFarm "hypr-themes" (
    [
      {
        name = "themes.json";
        path = pkgs.writeText "themes.json" (
          builtins.toJSON (
            lib.mapAttrsToList (name: theme: {
              inherit name;
              inherit (theme) mode;
              inherit (theme) palette;
            }) themes
          )
        );
      }
    ]
    ++ lib.mapAttrsToList (name: theme: {
      inherit name;
      path = mkTheme name theme;
    }) themes
  );

  # write the runtime configs that need both picks: the lock screen and
  # qt6ct. theme and font are separate state links, so neither can live in a
  # theme bundle alone
  defaultThemeJson = "${themesRoot}/${cfg.theme}/theme.json";
  defaultFontJson = "${fontsRoot}/${cfg.font.family}/font.json";
  lookApply = pkgs.writeShellApplication {
    name = "look-apply";
    runtimeInputs = with pkgs; [
      coreutils
      gnused
      jq
    ];
    text = ''
      state="''${XDG_STATE_HOME:-$HOME/.local/state}"
      cache="''${XDG_CACHE_HOME:-$HOME/.cache}"

      theme_json="$state/hypr-theme/theme.json"
      font_json="$state/hypr-font/font.json"
      [ -r "$theme_json" ] || theme_json=${lib.escapeShellArg defaultThemeJson}
      [ -r "$font_json" ] || font_json=${lib.escapeShellArg defaultFontJson}

      font="$(jq -r '.font // empty' "$font_json")"
      if [ -z "$font" ]; then
        font=${lib.escapeShellArg cfg.font.family}
      fi

      mkdir -p "$cache/hypr-theme"
      args=()
      while IFS=$'\t' read -r key value; do
        args+=(-e "s|@''${key}@|''${value}|g")
      done < <(jq -r '.palette | to_entries[] | [.key, (.value | ltrimstr("#"))] | @tsv' "$theme_json")
      args+=(-e "s|@font@|''${font}|g")
      args+=(-e "s|@wallpaper@|${./wallpaper.jpg}|g")

      sed "''${args[@]}" ${./templates/hyprlock.conf} > "$cache/hypr-theme/hyprlock.conf.tmp"
      mv "$cache/hypr-theme/hyprlock.conf.tmp" "$cache/hypr-theme/hyprlock.conf"

      theme_name="$(jq -r '.name // empty' "$theme_json")"
      mode="$(jq -r '.mode // "dark"' "$theme_json")"
      bundle="${themesRoot}/$theme_name"
      if [ "$mode" = light ]; then
        icons=Gruvbox-Plus-Light
      else
        icons=Gruvbox-Plus-Dark
      fi
      cat > "$cache/hypr-theme/qt6ct.conf.tmp" <<EOF
      [Appearance]
      style=Fusion
      custom_palette=true
      color_scheme_path=$bundle/qt6ct/colors/theme.conf
      icon_theme=$icons
      standard_dialogs=xdgdesktopportal
      [Fonts]
      fixed="$font,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
      general="$font,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
      [Interface]
      stylesheets=$bundle/qt6ct/qss/style.qss
      toolbutton_style=1
      menus_have_icons=false
      EOF
      mv "$cache/hypr-theme/qt6ct.conf.tmp" "$cache/hypr-theme/qt6ct.conf"
      mkdir -p "$HOME/.config/qt6ct" "$HOME/.config/qt5ct"
      ln -sfn "$cache/hypr-theme/qt6ct.conf" "$HOME/.config/qt6ct/qt6ct.conf"
      ln -sfn "$cache/hypr-theme/qt6ct.conf" "$HOME/.config/qt5ct/qt5ct.conf"
    '';
  };

  # switch the desktop to a theme without a rebuild: the state link, the copy
  # quickshell watches, and what is already running (borders, icon theme,
  # dark/light for the portal, kitty, the neovims, xwayland)
  themeApply = pkgs.writeShellApplication {
    name = "theme-apply";
    # hyprctl and the session's bus come from the session's own path: a copy
    # of hyprland from another pin would answer differently
    runtimeInputs = with pkgs; [
      coreutils
      glib
      jq
      lookApply
      neovim
      procps
      xorg.xrdb
    ];
    text = ''
      state="''${XDG_STATE_HOME:-$HOME/.local/state}"
      cache="''${XDG_CACHE_HOME:-$HOME/.cache}"

      theme=""
      if [ $# -ge 1 ]; then
        theme="$1"
      elif [ -f "$state/hypr-theme/name" ]; then
        theme="$(cat "$state/hypr-theme/name")"
      else
        exit 0
      fi

      bundle="${themesRoot}/$theme"
      if [ ! -d "$bundle" ]; then
        echo "no such theme: $theme" >&2
        echo "known: ${lib.concatStringsSep " " (lib.attrNames themes)}" >&2
        exit 2
      fi

      mkdir -p "$state" "$cache/hypr-theme"
      ln -sfn "$bundle" "$state/hypr-theme"
      # in place, not cp+mv: the file stays the user's (cp of a store file
      # leaves it read-only for the next activation) and quickshell's FileView
      # sees the write on the same inode
      cat "$bundle/theme.json" > "$cache/hypr-theme/theme.json"

      # what the portal and the gtk apps that follow it ask for
      if [ "$(cat "$bundle/mode")" = light ]; then
        scheme=prefer-light
        icons=Gruvbox-Plus-Light
      else
        scheme=prefer-dark
        icons=Gruvbox-Plus-Dark
      fi
      gsettings set org.gnome.desktop.interface color-scheme "$scheme" 2>/dev/null || true
      gsettings set org.gnome.desktop.interface icon-theme "$icons" 2>/dev/null || true

      # the window borders and the empty-desktop color hyprland draws now.
      # the config is lua here, so hyprctl keyword answers "unknown request";
      # eval goes through hl.config
      bg="$(jq -r '.palette.bg' "$bundle/theme.json" | tr -d '#')"
      hyprctl eval "hl.config({ general = { col = { active_border = \"rgb($(cat "$bundle/active"))\", inactive_border = \"rgb($(cat "$bundle/inactive"))\" } }, misc = { background_color = \"rgb(''${bg})\" } })" >/dev/null 2>&1 || true

      # kitty reloads its config on sigusr1, the include points at the link
      pkill -USR1 -x kitty 2>/dev/null || true

      # the running neovims: the theme module reads the new file and switches
      for sock in "''${XDG_RUNTIME_DIR:-/tmp}"/nvim.*; do
        [ -S "$sock" ] || continue
        nvim --server "$sock" --remote-send "<Esc>:lua require('theme').apply()<CR>" >/dev/null 2>&1 || true
      done

      # xwayland apps (nsxiv) take colors and the font from here
      xrdb -merge "$bundle/xresources" >/dev/null 2>&1 || true

      # the lock screen gets the new palette (and the current font)
      look-apply
    '';
  };
  # the fonts the menu offers. each is one directory with what the live
  # switch needs: the kitty line, the xresources line, a json for quickshell
  # the bar's fixed face stays in the menu even when it is not the family
  fontList = lib.unique (
    [
      cfg.font.family
      cfg.barFont
    ]
    ++ cfg.fonts
  );
  mkFont =
    name:
    pkgs.runCommandLocal "hypr-font" { } ''
      mkdir -p $out
      printf '%s\n' '${name}' > $out/name
      printf 'font_family %s\n' '${name}' > $out/kitty.conf
      printf 'Nsxiv.bar.font: %s:size=14\n' '${name}' > $out/xresources
      cp ${pkgs.writeText "font.json" (builtins.toJSON { font = name; })} $out/font.json
    '';
  fontsRoot = pkgs.linkFarm "hypr-fonts" (
    [
      {
        name = "fonts.json";
        path = pkgs.writeText "fonts.json" (builtins.toJSON fontList);
      }
    ]
    ++ map (name: {
      inherit name;
      path = mkFont name;
    }) fontList
  );

  # the same switch for the font: kitty reloads, the bar reads the json, gtk
  # apps follow at once (dconf); look-apply regenerates qt6ct.conf for the next
  # qt start and the lock screen
  fontApply = pkgs.writeShellApplication {
    name = "font-apply";
    runtimeInputs = with pkgs; [
      coreutils
      glib
      lookApply
      procps
      xorg.xrdb
    ];
    text = ''
      state="''${XDG_STATE_HOME:-$HOME/.local/state}"
      cache="''${XDG_CACHE_HOME:-$HOME/.cache}"

      font=""
      if [ $# -ge 1 ]; then
        font="$1"
      elif [ -f "$state/hypr-font/name" ]; then
        font="$(cat "$state/hypr-font/name")"
      else
        exit 0
      fi

      bundle="${fontsRoot}/$font"
      if [ ! -d "$bundle" ]; then
        echo "no such font: $font" >&2
        exit 2
      fi

      mkdir -p "$state" "$cache/hypr-font"
      ln -sfn "$bundle" "$state/hypr-font"
      cat "$bundle/font.json" > "$cache/hypr-font/font.json"

      # kitty re-reads its includes on sigusr1
      pkill -USR1 -x kitty 2>/dev/null || true

      # xwayland apps (nsxiv)
      xrdb -merge "$bundle/xresources" >/dev/null 2>&1 || true

      # gtk apps take the font from dconf and follow it while they run
      gsettings set org.gnome.desktop.interface font-name "$font 10" 2>/dev/null || true

      # the lock screen gets the new font (and the current palette)
      look-apply
    '';
  };
in
{
  options.dotfiles.appearance = {
    font.family = lib.mkOption {
      type = lib.types.str;
      default = "JetBrainsMono Nerd Font";
      description = "the one font family of the desktop: terminal, editor, menus and apps; the bar keeps barFont";
    };

    barFont = lib.mkOption {
      type = lib.types.str;
      default = "OpenMono Nerd";
      description = "the fixed face of the bar and its icons; the font menu leaves it alone";
    };

    fonts = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "JetBrainsMono Nerd Font"
        "FiraCode Nerd Font"
        "Hack Nerd Font"
        "Iosevka Nerd Font"
        "MesloLGL Nerd Font"
        "RobotoMono Nerd Font"
        "DejaVuSansM Nerd Font"
      ];
      description = "the fonts the tools menu offers besides font.family";
    };

    fontList = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      description = "font.family, barFont and the rest, unique";
    };

    fontsRoot = lib.mkOption {
      type = lib.types.path;
      readOnly = true;
      description = "the directory with every font bundle and fonts.json";
    };

    fontBundle = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      description = "the bundle of the configured font";
    };

    theme = lib.mkOption {
      type = lib.types.enum (lib.attrNames themes);
      default = "gruvbox-dark";
      description = "the theme built in; the tools menu can switch it at runtime until the next rebuild";
    };

    colors = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      readOnly = true;
      description = "the palette of the configured theme";
    };

    info = lib.mkOption {
      type = lib.types.attrs;
      readOnly = true;
      description = "the configured theme: its name, dark or light, and its neovim colorscheme";
    };

    themes = lib.mkOption {
      type = lib.types.attrs;
      readOnly = true;
      description = "all the themes, themes.nix";
    };

    themesRoot = lib.mkOption {
      type = lib.types.path;
      readOnly = true;
      description = "the directory with every theme bundle and themes.json";
    };

    bundle = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      description = "the bundle of the configured theme";
    };

    lookApply = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "the script that writes hyprlock and qt6ct configs from the theme and font state links";
    };
  };

  config = {
    dotfiles.appearance = {
      colors = current.palette;
      info = {
        name = cfg.theme;
        inherit (current) mode nvim;
      };
      inherit themes themesRoot;
      bundle = "${themesRoot}/${cfg.theme}";
      inherit fontList fontsRoot;
      fontBundle = "${fontsRoot}/${cfg.font.family}";
      inherit lookApply;
    };

    environment.systemPackages = [
      themeApply
      fontApply
      lookApply
    ];

    # the files that are not read from a directory: the x resources (nsxiv,
    # xrdb at session start) and zathura's conf. both follow the state link
    systemd.user.tmpfiles.rules = [
      "L+ %h/.Xresources - - - - %h/.local/state/hypr-theme/xresources"
      "d %h/.config/zathura - - - -"
      "L+ %h/.config/zathura/zathurarc - - - - %h/.local/state/hypr-theme/zathura/zathurarc"
    ];
  };
}
