{
  lib,
  callPackage,
  buildFHSEnv,
  # Opt-in Sunbird client mod (plugins / unlocker). Also bypasses the access
  # gate, so the DiscordPhoenixPatcher gate patch is skipped when this is on.
  withSunbird ? false,
  # Access-gate unlock via Vendicated/DiscordPhoenixPatcher (no client mods).
  # Ignored when withSunbird is true.
  withAccessGatePatch ? true,
  # Wrap the vendor binary in buildFHSEnv instead of autoPatchelf'ing it.
  useFHSEnv ? false,
}:

let
  unwrapped = callPackage ./unwrapped.nix {
    inherit withSunbird withAccessGatePatch;
    forFHSEnv = useFHSEnv;
  };

  runtime = unwrapped.passthru.runtime;
in
assert lib.assertMsg (!useFHSEnv || lib.elem "x86_64-linux" unwrapped.meta.platforms) (
  "discord-phoenix: useFHSEnv is only supported on ${lib.concatStringsSep ", " unwrapped.meta.platforms}"
);

if useFHSEnv then
  buildFHSEnv {
    inherit (unwrapped) pname version meta;

    # Discord's helper exits after handing off to the main process; killing the
    # FHS wrapper with it would take Discord down too.
    dieWithParent = false;

    # Match nixpkgs#599792 linux.nix FHS targetPkgs (+ tray/GIR/SSL extras).
    targetPkgs =
      pkgs:
      runtime.linked
      ++ runtime.dlopen
      ++ runtime.gstPlugins
      ++ runtime.gir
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
      export GI_TYPELIB_PATH=${runtime.giTypelibPath}''${GI_TYPELIB_PATH:+:$GI_TYPELIB_PATH}
      ${lib.optionalString withSunbird ''
        export LD_PRELOAD="${unwrapped.passthru.libphoenix}/lib/libphoenix.so''${LD_PRELOAD:+:$LD_PRELOAD}"
      ''}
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
