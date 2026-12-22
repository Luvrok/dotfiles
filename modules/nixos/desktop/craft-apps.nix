# the StoryTold apps as the upstream prebuilt AppImages. building them from
# source means compiling a rust workspace and its test suite on every update;
# the releases already ship a wrapped binary, so nix only extracts and wraps it
# bump the versions and hashes with `nix run .#update-craft-apps`
{ pkgs }:

let
  inherit (pkgs) appimageTools fetchurl;

  craftApp =
    {
      pname,
      version,
      hash,
    }:
    let
      src = fetchurl {
        url = "https://github.com/storytold/${pname}/releases/download/v${version}/${pname}-${version}-linux-x86_64.AppImage";
        inherit hash;
      };
      contents = appimageTools.extract {
        inherit pname version src;
      };
      desktop = "ai.storyteller.${pname}.desktop";
    in
    appimageTools.wrapType2 {
      inherit pname version src;

      # egui/wgpu apps: the renderer, wayland/x11 and the clipboard come from
      # the system, not from the appimage
      extraPkgs =
        p: with p; [
          dbus
          libx11
          libxcb
          libxcursor
          libxi
          libxkbcommon
          libxrandr
          vulkan-loader
          wayland
        ];

      extraInstallCommands = ''
        # the appimage also ships a <app>-cli, the mcp and automation entry
        # point. nix only wraps the gui binary, so expose the cli as well
        if [ -x ${contents}/usr/bin/${pname}-cli ]; then
          cat > $out/bin/${pname}-cli <<WRAPPER
#!${pkgs.runtimeShell}
exec ${contents}/usr/bin/${pname}-cli "\$@"
WRAPPER
          chmod +x $out/bin/${pname}-cli
        fi

        install -Dm444 ${contents}/${desktop} $out/share/applications/${desktop}
        if [ -d ${contents}/usr/share/icons ]; then
          mkdir -p $out/share
          cp -r ${contents}/usr/share/icons $out/share/icons
        fi
      '';
    };
in
{
  photocraft = craftApp {
    pname = "photocraft";
    version = "0.24.6";
    hash = "sha256-mXFV5sDu7IS5ABH10uQJQU1zC55i3BeyA/+xjty4mfo=";
  };

  vectorcraft = craftApp {
    pname = "vectorcraft";
    version = "0.27.0";
    hash = "sha256-H5nN5jWGRkmxZkAFke9amK8WF6h5ZmtahfNZsJD8XyU=";
  };

  wordcraft = craftApp {
    pname = "wordcraft";
    version = "0.21.0";
    hash = "sha256-yu6rLrOOsom1VmcMVl95K62Y/+WH26BF96fCgeEH+GM=";
  };

  gridcraft = craftApp {
    pname = "gridcraft";
    version = "0.20.0";
    hash = "sha256-Hbv48Rp6Ovbf8rfQlBB6JuL/KlAU1fualVNwfA8dIjU=";
  };

  pdfcraft = craftApp {
    pname = "pdfcraft";
    version = "0.23.2";
    hash = "sha256-jZL9p9L20MYct1PwJUVBl6X0ttD+kPps6If9Kgp6VFk=";
  };

  deckcraft = craftApp {
    pname = "deckcraft";
    version = "0.20.0";
    hash = "sha256-VTQ/s7Lcsf/KNWI7D4Mhze5ZY57frSxmowv7qWAFjtA=";
  };

  soundcraft = craftApp {
    pname = "soundcraft";
    version = "0.21.0";
    hash = "sha256-JoRKKPuQoEkbnRcKnULBAvdb4tIzQTCbZnof1FzvYhA=";
  };

  effectcraft = craftApp {
    pname = "effectcraft";
    version = "0.27.0";
    hash = "sha256-ajPzkvx0x/f+nGyUNvZ3PGAr/P0fnZdBHaKllKYesBc=";
  };

  figcraft = craftApp {
    pname = "figcraft";
    version = "0.21.0";
    hash = "sha256-y7pC5vkXPGjnbbv7weoI4L6XNhkbh2NTrjnpbg5EHic=";
  };

  filmcraft = craftApp {
    pname = "filmcraft";
    version = "0.21.1";
    hash = "sha256-AuSsC2PWfKqpQb3rrGlAhjnc0kiZXxoZ1SW2u8kMkcg=";
  };
}
