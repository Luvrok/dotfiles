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

      # the app lives on after the menu's helper exits: bwrap's default
      # --die-with-parent would take it down with that helper
      dieWithParent = false;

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
    version = "0.23.1";
    hash = "sha256-BXR7PlJ+HgoMHeOZcDYc84yPyn6NPjYB7yCC+w5t0X8=";
  };

  vectorcraft = craftApp {
    pname = "vectorcraft";
    version = "0.25.2";
    hash = "sha256-KiDo2H95zOlrJtHt7z5e70Sq+lpoe120KXXdRGXc5Tk=";
  };

  wordcraft = craftApp {
    pname = "wordcraft";
    version = "0.20.0";
    hash = "sha256-wcf4dK1rTNz/xiAU6vRPfwtYKWPZamzcNYhsxFzCB0E=";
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
    version = "0.26.0";
    hash = "sha256-NLs6oo4HrZEGUTN7VkiNjyMeXo/GQ9pmeCeeZgeyXos=";
  };

  figcraft = craftApp {
    pname = "figcraft";
    version = "0.19.0";
    hash = "sha256-O/VnzbN2zKAq2BP+ewu3Vk4tFOuU/6n4f+1YjnkdW1E=";
  };

  filmcraft = craftApp {
    pname = "filmcraft";
    version = "0.21.0";
    hash = "sha256-NHm1QTJfDOtjU6gyKvhbbk8U/gNfMiGQkG+NPPijuaU=";
  };
}
