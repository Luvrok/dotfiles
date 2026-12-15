{ pkgs, ... }:
let
  theme = pkgs.runCommandLocal "plymouth-theme-hud" { } ''
    d=$out/share/plymouth/themes/hud
    mkdir -p $d
    ${pkgs.python3}/bin/python3 ${./plymouth/generate.py} $d
    cp ${./plymouth/hud.script} $d/hud.script
    cat > $d/hud.plymouth <<EOF
    [Plymouth Theme]
    Name=HUD
    Description=Black and white HUD ring loader.
    ModuleName=script

    [script]
    ImageDir=$d
    ScriptFile=$d/hud.script
    EOF
  '';
in
{
  boot.plymouth = {
    enable = true;
    theme = "hud";
    themePackages = [ theme ];
  };
}
