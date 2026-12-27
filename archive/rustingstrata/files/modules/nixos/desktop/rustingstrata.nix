# RustingStrata, a pure-rust gguf engine for moe models that do not fit in
# vram (RustingStudio/RustingStrata). upstream has no flake, so the source is
# the flake input `rustingstrata-src` and this file only builds it: bump with
# `nix flake update rustingstrata-src`. the dependencies come from the
# source's own Cargo.lock (importCargoLock reads the checksums from it), so a
# bump needs no hash here either
{
  lib,
  stdenv,
  rustPlatform,
  makeWrapper,
  addDriverRunpath,
  pkg-config,
  oniguruma,
  vulkan-loader,
  xdg-utils,
  src,
}:

rustPlatform.buildRustPackage {
  pname = "rustingstrata";
  version = (lib.importTOML "${src}/Cargo.toml").package.version;

  inherit src;

  cargoLock.lockFile = "${src}/Cargo.lock";

  # .cargo/config.toml sets target-cpu=native, which would tie the cached
  # binary to the cpu it was built on: target x86-64-v3 like upstream's own
  # release binaries instead. an empty RUSTFLAGS keeps the default elsewhere;
  # the env value overrides the config file
  env.RUSTFLAGS = lib.optionalString stdenv.hostPlatform.isx86_64 "-C target-cpu=x86-64-v3";

  # `rustingstrata update` replaces the running binary, which a store path
  # must not allow. upstream only knows /usr and /opt as package-manager
  # installs, so /nix/store joins that list: the notice then says to update it
  # with the package manager instead of promising a self-update
  postPatch = ''
    substituteInPlace src/update.rs \
      --replace-fail 'p.starts_with("/usr/") || p.starts_with("/opt/")' \
      'p.starts_with("/usr/") || p.starts_with("/opt/") || p.starts_with("/nix/store/")'
  '';

  nativeBuildInputs = [
    pkg-config
    makeWrapper
    addDriverRunpath
  ];

  # vulkan-loader is loaded at runtime, the driver comes from /run/opengl-driver.
  # oniguruma: nixpkgs' cargo setup hook sets RUSTONIG_SYSTEM_LIBONIG, so the
  # tokenizers onig feature links the system regex library instead of
  # compiling its vendored copy
  buildInputs = [
    oniguruma
    vulkan-loader
  ];

  postInstall = ''
    wrapProgram $out/bin/rustingstrata \
      --prefix PATH : ${lib.makeBinPath [ xdg-utils ]} \
      --suffix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [ vulkan-loader ]
      }:${addDriverRunpath.driverLink}/lib

    # the run menu lists desktop entries, not PATH commands: the entry only
    # opens the chat page, the engine itself is the user service
    # (modules/home/services/rustingstrata.nix)
    install -Dm644 ${./rustingstrata.desktop} $out/share/applications/rustingstrata.desktop
    install -Dm644 ${./rustingstrata.svg} $out/share/icons/hicolor/scalable/apps/rustingstrata.svg
  '';

  # upstream ci only builds: the test suite wants a model and a working gpu
  doCheck = false;

  meta = {
    description = "Pure-Rust GGUF inference engine for MoE models that do not fit in VRAM";
    homepage = "https://github.com/RustingStudio/RustingStrata";
    changelog = "https://github.com/RustingStudio/RustingStrata/releases";
    license = lib.licenses.unfree;
    mainProgram = "rustingstrata";
    platforms = lib.platforms.linux;
  };
}
