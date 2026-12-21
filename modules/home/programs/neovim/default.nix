# the whole config is the ./nvim dir, lazy-lock.json included: a copy of it
# works on another machine. nothing here is generated from nix except
# lua/host.lua, which carries the one path that differs per host. the paths
# of the qml modules and hyprland's lua stubs are found from the binaries at
# startup (nvim/lua/lsp.lua). nix does the lock's link too
{
  config,
  lib,
  pkgs,
  ...
}:

let
  # lazy-lock.json is the repo's own file, linked out of the store: a store
  # link is read-only, :Lazy update could not write it, and it writes the
  # repo's copy, the one the next switch and a copy of the config use
  lock = "${config.local.repoDir}/modules/home/programs/neovim/nvim/lazy-lock.json";

  src = lib.cleanSourceWith {
    src = ./nvim;
    filter = path: _: baseNameOf path != "lazy-lock.json";
  };

  # the repo path is a host fact: the desktops keep the checkout in $HOME,
  # the servers get the deploy copy in /root/nixos-config. it is written next
  # to the config, so no lua file hardcodes it
  configDir = pkgs.runCommand "nvim-config" { } ''
    cp -r ${src} $out
    chmod -R u+w $out
    printf 'return {\n\trepo = "%s",\n}\n' "${config.local.repoDir}" > $out/lua/host.lua
  '';

  # lazygit's GitHub integration reads gh's token from the keyring, which
  # pass-secret-service decrypts with the pass GPG key; keep lazygit away
  # from gh config so it does not unlock pass or trigger pinentry
  lazygitNoGh = pkgs.writeShellScriptBin "lazygit" ''
    export GH_CONFIG_DIR="''${XDG_CACHE_HOME:-$HOME/.cache}/lazygit-no-gh"
    exec ${pkgs.lazygit}/bin/lazygit "$@"
  '';
in
{
  programs.neovim = {
    enable = true;
    defaultEditor = true;
    # the whole config dir is home.file below, init.lua included. without
    # this home-manager also writes its own ~/.config/nvim/init.lua and the
    # files build fails on the overlap; sideloading passes its init to the
    # wrapper instead
    sideloadInitLua = true;
  };

  programs.vim.enable = true;

  # the binaries the config calls itself: lazy builds telescope-fzf-native
  # and nvim-treesitter compiles parsers the first time nvim runs, telescope
  # greps with rg and finds files with fd, lazygit.nvim opens lazygit,
  # and the nix/lua/shell/markdown/yaml/json servers and formatters are the
  # ones used on a server. the heavy language toolchains (clangd, basedpyright,
  # qt, tex, typescript) stay on the desktops: they cost gigabytes and the
  # vps does not edit those languages. yazi is not here: the desktops take it
  # from programs.yazi, and a second copy in home.packages collides with the
  # wrapped one in the same profile
  home.packages = with pkgs; [
    gcc
    gnumake
    tree-sitter

    ripgrep
    fd
    lazygitNoGh

    nixd
    nixfmt
    lua-language-server
    stylua
    bash-language-server
    shellcheck
    marksman
    taplo
    yaml-language-server
    vscode-langservers-extracted
    prettierd
    beautysh
  ];

  home.file.".config/nvim" = {
    source = configDir;
    recursive = true;
  };

  home.file.".config/nvim/lazy-lock.json".source = config.lib.file.mkOutOfStoreSymlink lock;
}
