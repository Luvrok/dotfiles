{ ... }:

{
  imports = [
    ../fonts.nix
    ../qmk
    ../virtualisation.nix
    ../udevil.nix
    ../xdg
    ../qt
    ../gtk
    # off until the host turns them on
    ../hyprland
    ../docs-mcp
    ../notes-mcp
    ../mcp-update
    ../opencode-keys.nix
    ../wine-gaming
    ../roblox
  ];
}
