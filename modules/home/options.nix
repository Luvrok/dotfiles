# what the home modules need to know about the host. the desktops and root's
# home on the servers share the same zsh and neovim modules; only these two
# facts differ
{ config, lib, ... }:

{
  options.local = {
    desktop.enable = lib.mkEnableOption "the desktop-only parts of the user config";

    repoDir = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/HOME/infra/dotfiles";
      description = ''
        where the dotfiles checkout lives on this host. lazy-lock.json is
        linked out of the store into it, and neovim points nixd at the flake
        there.
      '';
    };
  };
}
