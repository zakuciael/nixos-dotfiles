{
  lib,
  callPackage,
  appimageTools,
  fetchurl,
  fetchFromGitHub,
  nodejs_24,
  # Opt-in Sunbird client mod (plugins / unlocker). Also bypasses the access
  # gate, so the DiscordPhoenixPatcher gate patch is skipped when this is on.
  withSunbird ? false,
  # Access-gate unlock via Vendicated/DiscordPhoenixPatcher (no client mods).
  # Ignored when withSunbird is true.
  withAccessGatePatch ? true,
}:

let
  applyAccessGatePatch = withAccessGatePatch && !withSunbird;

  # Build id + AppImage name from https://sunbird.tools / dl.redeem.saarland.
  buildId = "gd033504";
  appImageName = "discord-phoenix-linux-x64.AppImage";
  pname = "discord-phoenix";
  # X-AppImage-Version from the upstream desktop entry, plus the mirror build id.
  appVersion = "0.1.0.2498";
  version = "${appVersion}-${buildId}";

  src = fetchurl {
    url = "https://dl.redeem.saarland/desktop/${buildId}/${appImageName}";
    # Published on https://sunbird.tools/ next to the Linux x64 download link.
    hash = "sha256-NAqMDCyykU265/LyRIrlhRvFadrGG+6Znak1jhG/dyQ=";
  };

  # Gate patch only — experiments are intentionally not enabled.
  discordPhoenixPatcher = fetchFromGitHub {
    owner = "Vendicated";
    repo = "DiscordPhoenixPatcher";
    rev = "d832927885590c29d9d800a48f1cbb631df428ac";
    hash = "sha256-PZliEFn5HHtSTxA3m9dvXgJ24+jKVfTs97WKnpvyZVE=";
  };

  libphoenix = callPackage ./libphoenix.nix { };

  # wrapType2 re-extracts from src and drops postExtract, so patch via a custom
  # contents derivation and wrapAppImage (same pattern as pkgs/frame-control).
  appimageContents = appimageTools.extract {
    inherit pname version src;
    postExtract = lib.optionalString applyAccessGatePatch ''
      host="$out/usr/bin/discord-phoenix"
      if [ ! -f "$host" ]; then
        echo "discord-phoenix: expected $host inside the AppImage" >&2
        exit 1
      fi
      chmod u+w "$host"
      DISCORD_PHOENIX_PATCHER=${discordPhoenixPatcher} \
        ${lib.getExe nodejs_24} --experimental-strip-types ${./apply-access-gate.mjs} "$host"
    '';
  };
in
appimageTools.wrapAppImage {
  inherit pname version;
  contents = appimageContents;

  # Discord's helper exits after handing off to the main process; killing the
  # FHS wrapper with it would take Discord down too.
  dieWithParent = false;

  # Sourced from /etc/profile inside the sandbox, so LD_PRELOAD is visible to
  # the AppImage but stays out of the host environment.
  profile = lib.optionalString withSunbird ''
    export LD_PRELOAD="${libphoenix}/lib/libphoenix.so''${LD_PRELOAD:+:$LD_PRELOAD}"
  '';

  extraInstallCommands = ''
    install -Dm644 ${appimageContents}/com.discord.libdiscord.desktop \
      $out/share/applications/${pname}.desktop
    if ! grep -q '^MimeType=' $out/share/applications/${pname}.desktop; then
      echo 'MimeType=x-scheme-handler/discord;' >> $out/share/applications/${pname}.desktop
    fi

    cp -r ${appimageContents}/usr/share/icons $out/share/icons
  '';

  passthru = {
    inherit buildId;
    inherit withSunbird withAccessGatePatch;
    updateScript = ./update.sh;
  }
  // lib.optionalAttrs withSunbird { inherit libphoenix; }
  // lib.optionalAttrs applyAccessGatePatch { inherit discordPhoenixPatcher; };

  meta = {
    description = "Discord's native Rust client";
    homepage = "https://discord.com/";
    # Discord client is proprietary; Sunbird is EUPL-1.2; DiscordPhoenixPatcher is ISC.
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    mainProgram = pname;
    platforms = [ "x86_64-linux" ];
  };
}
