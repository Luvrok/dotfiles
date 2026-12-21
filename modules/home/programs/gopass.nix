{ config, ... }:

{
  # gopass keeps using the existing pass store in place (same .gpg files,
  # .gpg-id and git history). autosync/autopush stay off like pass: commits
  # are local until a manual sync.
  xdg.configFile."gopass/config".text = ''
    [core]
    autosync = false
    autopush = false
    [mounts]
    path = ${config.home.homeDirectory}/.password-store
  '';
}
