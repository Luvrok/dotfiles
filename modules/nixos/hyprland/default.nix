# hyprland: the desktop session. the bar, the wallpaper, the notifications
# and the menus are quickshell. modules/nixos/desktop imports this
{
  config,
  lib,
  pkgs,
  pkgs-hypr,
  username,
  ...
}:

let
  cfg = config.dotfiles.hyprland;
  look = config.dotfiles.appearance;
  rgb = lib.removePrefix "#";
  # the theme as the bar and the menus see it: the configured one here, the
  # theme menu rewrites the cache copy at runtime
  themeVars = look.colors // {
    font = look.font.family;
    bar-font = look.barFont;
    name = look.info.name;
    mode = look.info.mode;
  };
  themeQml = pkgs.writeText "Theme.qml" (
    builtins.replaceStrings (map (k: "@${k}@") (builtins.attrNames themeVars)) (map (
      k: themeVars.${k}
    ) (builtins.attrNames themeVars)) (builtins.readFile ./quickshell/Theme.qml)
  );
  # the fonts the font menu offers
  fontsJson = pkgs.writeText "fonts.json" (builtins.toJSON look.fontList);
  # the list behind the theme menu, with the colors it previews
  themesJson = pkgs.writeText "themes.json" (
    builtins.toJSON (
      lib.mapAttrsToList (name: theme: {
        inherit name;
        inherit (theme) mode palette;
      }) look.themes
    )
  );
in
{
  options.dotfiles.hyprland.enable = lib.mkEnableOption "the hyprland session with its quickshell";

  config = lib.mkIf cfg.enable {
    services.displayManager.defaultSession = "hyprland";

    # from nixpkgs-hypr, the snapshot this desktop is tested on (flake.nix):
    # a nixpkgs update must not move the compositor, the shell or the portal
    # out from under the config
    programs.hyprland = {
      enable = true;
      package = pkgs-hypr.hyprland;
      portalPackage = pkgs-hypr.xdg-desktop-portal-hyprland;
    };

    # the compositor loads the gpu driver from /run/opengl-driver, and its
    # libgbm and the driver have to be one mesa: both from the snapshot
    hardware.graphics = {
      package = pkgs-hypr.mesa;
      package32 = pkgs-hypr.pkgsi686Linux.mesa;
    };

    # both look in XDG_CONFIG_DIRS (/etc/xdg) after ~/.config: hyprland for
    # hypr/hyprland.lua, quickshell for quickshell/<name> (qs -c hyprland).
    # hyprland checks its config while the system builds, so an update that
    # changes the lua api fails nixos-rebuild, not the next login. the border
    # colors are the palette's (modules/nixos/appearance); theme-apply
    # overrides them at runtime
    environment.etc."xdg/hypr/hyprland.lua".source = pkgs.runCommand "hyprland.lua" { } ''
      mkdir run
      cat > hyprland.lua <<'EOF'
      ${builtins.readFile ./hyprland.lua}
      EOF
      sed -i \
        -e 's|@sel-rgb@|${rgb look.colors.sel}|' \
        -e 's|@border-rgb@|${rgb look.colors.border}|' \
        -e 's|@bg-rgb@|${rgb look.colors.bg}|' \
        hyprland.lua
      XDG_RUNTIME_DIR=$PWD/run HOME=$PWD \
        ${config.programs.hyprland.package}/bin/Hyprland --verify-config -c hyprland.lua --i-am-really-stupid
      cp hyprland.lua $out
    '';
    # the quickshell config, with what the host has on (Features.qml) written
    # in. jarvis off: its menu, bar icon and key stay in the code and do
    # nothing, and its line is gone from the keys menu. the theme's name and
    # palette go into Theme.qml, and themes.json is the list the theme menu
    # draws
    environment.etc."xdg/quickshell/hyprland".source = pkgs.runCommand "quickshell-hyprland" { } ''
      cp -r ${./quickshell} $out
      chmod -R u+w $out
      cp ${themeQml} $out/Theme.qml
      cp ${themesJson} $out/themes.json
      cp ${fontsJson} $out/fonts.json
      cat > $out/Features.qml <<'EOF'
      pragma Singleton

      import QtQuick

      QtObject {
          // jarvis is off while its flake input is out, its key goes too
          readonly property bool jarvis: false
      }
      EOF
      sed -i '/^ *mod+ctrl+j  *jarvis$/d' $out/keys.conf
    '';
    # the idle timer, started from hyprland.lua; it runs the lock screen with
    # the config look-apply writes from the current theme and font
    # (modules/nixos/appearance)
    environment.etc."xdg/hypr/hypridle.conf".text =
      builtins.replaceStrings [ "@home@" ] [ config.users.users.${username}.home ]
        (builtins.readFile ./hypridle.conf);
    # jarvis' menu and bar icon (Luvrok/jarvis): its build checks them (no
    # rounded shapes) while services.jarvis is enabled. off with the input
    # services.jarvis.ui.qmlFiles = [
    #   ./quickshell/menus/Jarvis.qml
    #   ./quickshell/widgets/MicTile.qml
    #   ./quickshell/widgets/JarvisBar.qml
    # ];
    # the lock screen's password (hyprlock, hyprlock.conf): hyprland's own
    # session lock, the compositor restores it if the locker dies
    security.pam.services.hyprlock = { };

    # the run menu's xray mode (tab): an app through xray
    environment.etc."proxychains-xray.conf".source = ./proxychains.conf;

    environment.systemPackages = with pkgs; [
      # the shell too: its qml api changes with the compositor's, same pin
      pkgs-hypr.quickshell
      # askpass for sudo -A and ssh, the quickshell menu answers it
      (writeShellApplication {
        name = "hypr-askpass";
        runtimeInputs = [ quickshell ];
        text = builtins.readFile ./quickshell/scripts/askpass;
      })
      # rofi -dmenu for scripts, the librewolf tab switcher's host uses it
      # (modules/home/programs/librewolf)
      (writeShellApplication {
        name = "hypr-dmenu";
        runtimeInputs = [
          quickshell
          coreutils
          gnused
        ];
        text = builtins.readFile ./quickshell/scripts/dmenu;
      })
      # "save as" through the file chooser portal (termfilechooser), the
      # screenshot's shift+s
      (writers.writePython3Bin "hypr-savefile" {
        libraries = [ python3Packages.jeepney ];
      } (builtins.readFile ./quickshell/scripts/savefile))
      # pinentry for gpg-agent, the same menu. modules/home/programs/gpg.nix picks it
      # while quickshell runs
      (writeShellApplication {
        name = "hypr-pinentry";
        # gpg-agent may start it with a bare PATH
        runtimeInputs = [
          quickshell
          coreutils
        ];
        text = builtins.readFile ./quickshell/scripts/pinentry;
      })
      # the live wallpapers (quickshell/Wall.qml, WallMenu.qml): the picker's
      # previews and, per monitor, whether a window covers the wallpaper
      (writeShellApplication {
        name = "wall-state";
        runtimeInputs = [
          jq
          config.programs.hyprland.package
        ];
        text = builtins.readFile ./quickshell/scripts/wall-state;
      })
      (writeShellApplication {
        name = "wall-thumb";
        runtimeInputs = [
          ffmpeg-headless
          coreutils
        ];
        text = builtins.readFile ./quickshell/scripts/wall-thumb;
      })
      # pause/play the video in mpvpaper's mpv without killing it
      (writers.writePython3Bin "wall-ipc" { } (builtins.readFile ./quickshell/scripts/wall-ipc))
      # the videos the picker offers: the live folder and steam's wallpaper
      # engine workshop
      (writeShellApplication {
        name = "wall-list";
        runtimeInputs = [
          findutils
          coreutils
          gawk
        ];
        text = builtins.readFile ./quickshell/scripts/wall-list;
      })
      # plays the video on the background layer, Wallpaper.qml runs one per
      # output and pauses it while the screen is covered
      mpvpaper

      # started from hyprland.lua: the idle timer and the lock screen. they
      # come from the same snapshot as the compositor, their wayland
      # protocols move with it
      pkgs-hypr.hypridle
      pkgs-hypr.hyprlock
      wlsunset
      wl-clipboard
      cliphist
      grim
      slurp

      # quickshell/scripts: record, bt-pair, wifi, apps and route (pw-dump,
      # pw-link)
      pipewire
      wf-recorder
      wlr-randr
      expect
      jq
      iproute2
      hyprprop
      # pass types the login with it
      wtype
      # the player's visualizer
      cava
      # the run menu's alt+enter
      proxychains-ng
      # the tools menu: color picker, calc, the emoji's names
      hyprpicker
      libqalculate
      unicode-emoji
    ];

    # the emoji menu reads /run/current-system/sw/share/unicode/emoji
    environment.pathsToLink = [ "/share/unicode" ];

    # hyprland.lua starts and stops it. hyprland ships the same unit now
    # (share/systemd/user), but nixpkgs doesn't install systemd.packages for
    # it, so this one is the installed one: keep it equal to the package's,
    # PropagatesStopTo included
    systemd.user.targets.hyprland-session = {
      description = "hyprland compositor session";
      documentation = [ "man:systemd.special(7)" ];
      bindsTo = [ "graphical-session.target" ];
      wants = [ "graphical-session-pre.target" ];
      after = [ "graphical-session-pre.target" ];
      unitConfig.PropagatesStopTo = [ "graphical-session.target" ];
    };

    # gtk on wayland takes theme, icons, font and cursor from dconf through the
    # settings portal and skips settings.ini, so the same as modules/nixos/gtk's
    # settings.ini goes here. the values come from modules/nixos/appearance.
    # the first database is locked: the gtk theme and the cursor never change,
    # and a value in the user db (home-manager's old gtk module left
    # gtk-theme=gruvbox-dark there, a theme that's gone) would win otherwise.
    # the second one is only a default: theme-apply and font-apply write the
    # icons, the font and the color scheme with gsettings, so they must stay
    # writable, and the user db keeps what they wrote
    programs.dconf.profiles.user.databases = [
      {
        lockAll = true;
        settings."org/gnome/desktop/interface" = {
          gtk-theme = "flat";
          cursor-theme = "Vanilla-DMZ";
          cursor-size = lib.gvariant.mkInt32 32;
        };
      }
      {
        settings."org/gnome/desktop/interface" = {
          icon-theme = "Gruvbox-Plus-${if look.info.mode == "dark" then "Dark" else "Light"}";
          font-name = "${look.font.family} 10";
          # what the settings portal reports as org.freedesktop.appearance:
          # libadwaita apps, firefox and others follow it while they run
          color-scheme = if look.info.mode == "dark" then "prefer-dark" else "prefer-light";
        };
      }
    ];
  };
}
