# root's home on kessel, mos-eisley and jedha: the same zsh and neovim
# modules as the desktops, without the gui packages, the desktop services and
# the desktop-only aliases. the repo is the deploy copy, not a checkout
{ pkgs, ... }:

{
  imports = [
    ./options.nix
    ./programs/git.nix
    ./programs/neovim
    ./programs/zsh
  ];

  local.repoDir = "/root/nixos-config";

  # the file manager yazi.nvim launches in nvim. the desktops get it from
  # programs.yazi, the servers have no gui module for it
  home.packages = with pkgs; [
    yazi
  ];

  home.username = "root";
  home.homeDirectory = "/root";
  home.stateVersion = "26.05";
}
