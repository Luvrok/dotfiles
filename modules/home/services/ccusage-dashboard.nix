# the token usage dashboard for opencode and pi: a user service so it reads
# the logged-in user's agent data. loopback only, options come from the
# project's home-manager module (Luvrok/ccusage-dashboard)
{
  inputs,
  lib,
  osConfig,
  ...
}:

{
  imports = [ inputs.ccusage-dashboard.homeManagerModules.default ];

  services.ccusage-dashboard = lib.mkIf (osConfig.dotfiles.ccusage-dashboard.enable or false) {
    enable = true;
    host = "127.0.0.1";
    port = 11436;
    ttlSeconds = 60;
  };
}
