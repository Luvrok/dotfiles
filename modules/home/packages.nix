{ pkgs, ... }:

{
  home.packages = with pkgs; [
    # based
    direnv
    kitty
    fish
    fastfetch
    p7zip
    ly
    figlet

    # passwords
    gopass
    pinentry-curses
    pwgen
    libsecret

    poppler-utils
    dragon-drop
    # youtube (and other sites) in mpv, the mpv-pip extension too
    yt-dlp
  ];
}
