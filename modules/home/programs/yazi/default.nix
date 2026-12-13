{
  pkgs,
  config,
  lib,
  ...
}:

let
  inherit (lib) getExe;
  yatline-gruvbox = pkgs.fetchFromGitHub {
    owner = "imsi32";
    repo = "yatline-gruvbox.yazi";
    rev = "f570b77bf848db8663318cf0fe766c9c2b9d9f26";
    hash = "sha256-IVdcP4aLlPE6y6tUuHImYSLJOCPdA3pw4lKu42W7flk=";
  };
  bunny = pkgs.fetchFromGitHub {
    owner = "stelcodes";
    repo = "bunny.yazi";
    rev = "71b14a3d624572f4884354c2e218296e9ece07cc";
    hash = "sha256-uQO0C00yOFPWq8KEO/kEZM6tFZRc9SiXfgN7kzlwDeA=";
  };
  # newer than the nixpkgs pin, the old one has no `set` option yet
  full-border = pkgs.fetchFromGitHub {
    owner = "yazi-rs";
    repo = "plugins";
    rev = "1ef5fe02a6122f8f3bb47a41056aab3f4b8598bf";
    hash = "sha256-Nz6AvWAiwdmH2HJ2vA3rMfbDDHSkXG20Ml6vc5yrjRM=";
  };
in
{
  programs.yazi = {
    enable = true;
    enableBashIntegration = true;
    enableZshIntegration = true;

    extraPackages = with pkgs; [
      sox
    ];

    plugins = {
      full-border = "${full-border}/full-border.yazi";
      inherit (pkgs.yaziPlugins) smart-enter;
      inherit (pkgs.yaziPlugins) jump-to-char;
      inherit (pkgs.yaziPlugins) smart-filter;
      inherit (pkgs.yaziPlugins) githead;
      inherit (pkgs.yaziPlugins) clipboard;

      inherit bunny;
      inherit yatline-gruvbox;
      inherit (pkgs.yaziPlugins) yatline;

      # todo:
      # vcs-files
      # chmod
      # augment-command
    };

    initLua = ./init.lua;

    keymap = {
      input = {
        prepend_keymap = [
          # https://yazi-rs.github.io/docs/tips#close-input-by-esc
          {
            on = [ "<Esc>" ];
            run = "close";
            desc = "Cancel input";
          }
        ];
      };
      mgr = {
        prepend_keymap = [
          {
            on = [
              "d"
              "d"
            ];
            run = "remove --permanently";
            desc = "Delete permanently";
          }
          {
            on = [
              "m"
              "k"
            ];
            run = "create --dir";
            desc = "Create directory";
          }
          {
            on = [
              "m"
              "v"
            ];
            run = ''shell --block -- d=$(${getExe pkgs.fd} --type d --hidden --exclude .git . ~ | ${getExe pkgs.fzf}) || exit; d=''${d%/}; set -- %s; mv -i -- "$@" "$d" && ya emit reveal "$d/''${1##*/}"'';
            desc = "Move to dir (fzf)";
          }
          {
            on = [
              "r"
              "r"
            ];
            run = "rename";
            desc = "Rename";
          }
          {
            on = [
              "c"
              "p"
            ];
            run = "yank";
            desc = "Copy (toggle)";
          }
          {
            on = [
              "c"
              "t"
            ];
            run = "yank --cut";
            desc = "Cut (toggle)";
          }
          {
            on = [ "." ];
            run = "hidden toggle";
            desc = "Toggle hidden files";
          }
          {
            on = [
              "p"
              "p"
            ];
            run = "paste";
            desc = "Paste";
          }
          {
            on = [
              "f"
              "h"
            ];
            run = ''shell --block -- p=$(${getExe pkgs.fd} --hidden --exclude .git . ~ | ${getExe pkgs.fzf}) && { [ -d "$p" ] && ya emit cd "$p" || ya emit reveal "$p"; }'';
            desc = "fuzzy find in home";
          }
          {
            on = [
              "u"
              "u"
            ];
            run = "shell --block -- ${pkgs.unzip}/bin/unzip %h";
            desc = "Unzip file";
          }
          {
            on = [
              "d"
              "l"
            ];
            run = "link --relative";
            desc = "link file";
          }
          {
            on = [ "<C-f>" ];
            run = "find";
            desc = "Find";
          }
          # some plugins keymaps
          {
            on = [
              "f"
              "s"
            ];
            run = "plugin smart-filter";
            desc = "Smart filter";
          }
          {
            on = [
              "f"
              "j"
            ];
            run = "plugin jump-to-char";
            desc = "Jump to char";
          }
          {
            on = [ "<Enter>" ];
            run = "plugin smart-enter";
            desc = "Enter directory or open selected";
          }
          {
            on = [ "<Right>" ];
            run = "plugin smart-enter";
            desc = "Enter directory or open selected";
          }
          {
            on = [ "l" ];
            run = "plugin smart-enter";
            desc = "Enter directory or open selected";
          }
          {
            on = [
              "d"
              "r"
            ];
            run = "shell -- ${getExe pkgs.dragon-drop} -x -T -i -s 128 %h";
          }
          # clipboard.yazi
          {
            on = [
              "c"
              "c"
            ];
            run = [
              "yank"
              "plugin clipboard -- --action=copy"
            ];
            desc = "Yank selected files (copy)";
          }
          # nvim
          {
            on = [
              "n"
              "n"
            ];
            run = "shell --block -- ${getExe pkgs.neovim} .";
            desc = "nvim new";
          }
          # bookmarks
          {
            on = ";";
            run = "plugin bunny";
            desc = "Start bunny.yazi";
          }
          {
            on = "'";
            run = "plugin bunny fuzzy";
            desc = "Start bunny.yazi fuzzy";
          }
          # terminal with nvim
          {
            on = [
              "n"
              "t"
            ];
            run = "shell --orphan -- ${getExe pkgs.kitty} -e ${getExe pkgs.neovim} .";
            desc = "nvim new terminal";
          }
        ];
      };
    };

    settings = {
      mgr = {
        ratio = [
          1
          3
          4
        ];
        sort_by = "natural";
        # linemode = "size"; # folder count works so bad, git plugin also dont work at all
        show_hidden = false;
        show_symlink = true;
        mouse_events = [
          "click"
          "scroll"
          "touch"
          "move"
          "drag"
        ];
      };
      opener = {
        edit = [
          {
            run = "nvim %s";
            block = true;
          }
        ];
        image = [
          {
            # the clicked file first, then its folder, so the arrows walk the folder
            run = "nsxiv %s1 %d1";
            orphan = true;
            desc = "nsxiv";
          }
        ];
      };
      open = {
        prepend_rules = [
          {
            mime = "image/*";
            use = [
              "image"
              "reveal"
            ];
          }
        ];
      };
      preview = {
        cache_dir = "${config.xdg.cacheHome}/yazi/preview-cache";
        tab_size = 2;
        max_width = 1920;
        image_filter = "lanczos3";
        image_delay = 30;
        image_quality = 90;
        wrap = "yes";
      };
      tasks = {
        image_alloc = 268435456; # 256MB
        image_bound = [
          0
          0
        ];
        suppress_preload = true;
      };
    };
    # the flavor and the yatline colors come from the theme bundle
    # (modules/nixos/appearance): the directory follows the state link, so a
    # theme switch changes what yazi reads on its next start
    flavors = {
      theme = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.local/state/hypr-theme/yazi";
    };
    theme = {
      indicator.preview = {
        underline = false;
      };
      icon = {
        globs = [ ];
        dirs = [ ];
        files = [ ];
        exts = [ ];
        conds = [ ];
      };
      flavor = {
        use = "theme";
        dark = "theme";
        light = "theme";
      };
    };
  };
}
