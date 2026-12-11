{ pkgs, ... }:

let
  # OpenMono Nerd: OpenMono with the nerd font icons, built for terminals.
  # the family has one width and four styles, so it is not a replacement for
  # the nerd-fonts set above; upstream ships a release zip, not a source tree
  openmono-nerd = pkgs.stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "openmono-nerd";
    version = "1.001";

    src = pkgs.fetchurl {
      url = "https://github.com/anomalyco/openmono/releases/download/v${finalAttrs.version}/OpenMonoNerd-${finalAttrs.version}.zip";
      hash = "sha256-HOQfwJ7BgCROzBwV0B2it1X+SRKMR5ZLiiPnYx3A5mc=";
    };

    nativeBuildInputs = [ pkgs.unzip ];

    dontBuild = true;

    installPhase = ''
      runHook preInstall

      install -Dm644 -t $out/share/fonts/truetype/OpenMonoNerd ttf/*.ttf

      runHook postInstall
    '';

    meta = {
      description = "OpenMono with nerd font icons, for terminals";
      homepage = "https://github.com/anomalyco/openmono";
      license = pkgs.lib.licenses.ofl;
      platforms = pkgs.lib.platforms.all;
    };
  });
in
{
  fonts = {
    enableDefaultPackages = true;
    fontconfig.enable = true;
    packages = with pkgs; [
      # --- icons ---
      adwaita-icon-theme
      material-icons
      material-design-icons

      # --- fonts ---
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
      fira-code-symbols
      jetbrains-mono
      font-awesome_6
      sarasa-gothic
      noto-fonts-cjk-sans
      nerd-fonts.fira-code
      nerd-fonts.jetbrains-mono
      nerd-fonts.dejavu-sans-mono
      nerd-fonts.hack
      nerd-fonts.roboto-mono
      nerd-fonts.droid-sans-mono
      nerd-fonts.ubuntu
      nerd-fonts.iosevka
      nerd-fonts.meslo-lg
      nerd-fonts.victor-mono
      openmono-nerd
    ];
  };
}
