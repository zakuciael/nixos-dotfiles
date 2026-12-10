{
  lib,
  rustPlatform,
  clang,
  fetchFromGitHub,
  fetchgit,
  pkg-config,
  sqlite,
  patchelf,
  # dlopen'd by phoenix_runtime_desktop::fetch::curl and related loaders.
  curl,
  fontconfig,
  gst_all_1,
  wayland,
  libxcb,
}:

let
  # Discord Phoenix unlocker / plugin runtime (LD_PRELOAD on Linux).
  # Keep in sync with update.py / Sunbird pins.
  version = "0.7.0-2026.12.06.1600-d399569";

  src = fetchFromGitHub {
    owner = "sunbird-tools";
    repo = "sunbird";
    rev = "d3995695792f4e0740cc0657b18864620d7ed0ae";
    hash = "sha256-qPrUlM7cZCxi/ULNMxJgZ4Ta8uwT4czafnHk6z44nBA=";
  };

  # Take the sunhook URL and rev from Cargo.lock so the fetch matches the
  # vendored crate. Vendoring only keeps rust/sunhook-sys; build.rs still reads
  # ../../shadowhook from the full sunhook repo.
  sunhookHash = "sha256-h/p1DNJd2gfhzq351GmE03WPmHyIEtfkspYdRi4NB8g=";
  sunhookLock =
    lib.findFirst (p: p.name == "sunhook-sys") (throw "sunhook-sys is not in Cargo.lock")
      (lib.importTOML "${src}/Cargo.lock").package;
  sunhookSource = builtins.match "git\\+([^?#]+)(\\?[^#]*)?#(.+)" sunhookLock.source;
  sunhook = fetchgit {
    url = builtins.elemAt sunhookSource 0;
    rev = builtins.elemAt sunhookSource 2;
    hash = sunhookHash;
  };

  # Sonames libphoenix dlopens at runtime (not DT_NEEDED).
  dlopenPath = lib.makeLibraryPath [
    curl.out
    fontconfig
    gst_all_1.gstreamer
    wayland
    libxcb
  ];
in
rustPlatform.buildRustPackage {
  pname = "libphoenix";
  inherit src version;

  cargoLock = {
    lockFile = "${src}/Cargo.lock";
    outputHashes."sunhook-sys-0.1.0" = sunhookHash;
  };

  # Vendor dir is $NIX_BUILD_TOP/cargo-vendor-dir, so ../../shadowhook resolves
  # to $NIX_BUILD_TOP/shadowhook.
  postUnpack = ''
    ln -s ${sunhook}/shadowhook "$NIX_BUILD_TOP/shadowhook"
  '';

  # build.rs normally reads the version from git; the Nix source has no .git.
  postPatch = ''
    cat > crates/runtime/build.rs <<EOF
    fn main() {
        println!("cargo:rustc-env=PHOENIX_VERSION=${version}");
    }
    EOF
  '';

  # nixpkgs cargo hooks make libsqlite3-sys prefer system SQLite; sunhook-sys
  # runs `clang` by name on Linux (gcc turns a 16-byte write into libatomic).
  nativeBuildInputs = [
    pkg-config
    clang
    patchelf
  ];
  buildInputs = [ sqlite ];

  cargoBuildFlags = [
    "-p"
    "phoenix-loader"
  ];
  # cdylib only — cargo install would not place libphoenix.so.
  dontCargoInstall = true;
  doCheck = false;

  installPhase = ''
    runHook preInstall
    so="$(find target -name libphoenix.so -print -quit)"
    install -Dm755 "$so" $out/lib/libphoenix.so
    runHook postInstall
  '';

  # Must run after the default fixup patchelf, which otherwise drops paths for
  # libraries that are only dlopen'd (curl, fontconfig, gstreamer, …).
  postFixup = ''
    old_rpath="$(patchelf --print-rpath "$out/lib/libphoenix.so" 2>/dev/null || true)"
    patchelf --set-rpath "\$ORIGIN:${dlopenPath}''${old_rpath:+:$old_rpath}" \
      "$out/lib/libphoenix.so"
  '';

  meta = {
    description = "Sunbird mod loader for Discord Phoenix";
    homepage = "https://github.com/sunbird-tools/sunbird";
    license = lib.licenses.eupl12;
    platforms = [ "x86_64-linux" ];
  };
}
