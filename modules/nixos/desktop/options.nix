{ lib, ... }:

{
  options.videoDrivers = lib.mkOption {
    type = lib.types.listOf lib.types.str;
  };
  options.fontSize = lib.mkOption {
    type = lib.types.int;
  };
  # the engine itself is the user service in modules/home/services; it is
  # here because the router points at the host's model collection
  options.dotfiles.rustingstrata.enable = lib.mkEnableOption "the rustingstrata user service and its model router";
}
