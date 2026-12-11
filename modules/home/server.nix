# root's home on kessel, mos-eisley and jedha: the same zsh and neovim
# modules as the desktops, without the gui packages, the desktop services and
# the desktop-only aliases. the repo is the deploy copy, not a checkout
{ ... }:

{
  imports = [
    ./options.nix
    ./programs/git.nix
    ./programs/neovim
    ./programs/zsh
  ];

  local.repoDir = "/root/nixos-config";

  home.username = "root";
  home.homeDirectory = "/root";
  home.stateVersion = "26.05";
}
