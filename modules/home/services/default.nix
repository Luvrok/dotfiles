{ ... }:

{
  imports = [
    ./ccusage-dashboard.nix
    ./pass-secret-service.nix
    ./rustingstrata.nix
    ./vault-git.nix
  ];
}
