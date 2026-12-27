{ lib, ... }:

{
  options.videoDrivers = lib.mkOption {
    type = lib.types.listOf lib.types.str;
  };
  options.fontSize = lib.mkOption {
    type = lib.types.int;
  };
  # the token-usage dashboard for opencode and pi, a user service on loopback
  options.dotfiles.ccusage-dashboard.enable = lib.mkEnableOption "the ccusage token usage dashboard user service";
}
