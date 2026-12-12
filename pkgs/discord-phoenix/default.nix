{
  lib,
  stdenv,
  callPackage,
  buildFHSEnv,
  # Wrap the vendor binary in buildFHSEnv instead of autoPatchelf'ing it.
  useFHSEnv ? false,
}:

let
  unwrapped = callPackage ./unwrapped.nix {
    forFHSEnv = useFHSEnv;
  };

  runtime = unwrapped.passthru.runtime;
in
assert lib.assertMsg (
  !useFHSEnv || stdenv.hostPlatform.isLinux
) "discord-phoenix: useFHSEnv is only supported on Linux";

if useFHSEnv then
  buildFHSEnv {
    inherit (unwrapped) pname version meta;

    # Discord's helper exits after handing off to the main process; killing the
    # FHS wrapper with it would take Discord down too.
    dieWithParent = false;

    targetPkgs =
      pkgs:
      let
        runtime = pkgs.callPackage ./runtime.nix { };
      in
      runtime.linked
      ++ runtime.dlopen
      ++ runtime.gstPlugins
      ++ runtime.tools
      ++ [
        pkgs.mesa
        pkgs.cacert
      ];

    # Sourced from /etc/profile inside the sandbox.
    profile = ''
      export SSL_CERT_FILE=${runtime.sslCertFile}
      export NIX_SSL_CERT_FILE=${runtime.sslCertFile}
      export CURL_CA_BUNDLE=${runtime.sslCertFile}
    '';

    runScript = "${unwrapped}/opt/discord-phoenix/bin/discord-phoenix";

    extraInstallCommands = ''
      mkdir -p "$out/share"
      ln -s ${unwrapped}/share/applications "$out/share/applications"
      ln -s ${unwrapped}/share/doc "$out/share/doc"
      if [ -d ${unwrapped}/share/icons ]; then
        ln -s ${unwrapped}/share/icons "$out/share/icons"
      fi
    '';

    passthru = unwrapped.passthru // {
      inherit unwrapped useFHSEnv;
    };
  }
else
  unwrapped.overrideAttrs (old: {
    passthru = old.passthru // {
      inherit unwrapped useFHSEnv;
    };
  })
