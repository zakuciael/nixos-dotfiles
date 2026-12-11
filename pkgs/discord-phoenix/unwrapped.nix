{
  lib,
  stdenv,
  callPackage,
  fetchurl,
  fetchFromGitHub,
  brotli,
  nodejs_24,
  autoPatchelfHook,
  addDriverRunpath,
  copyDesktopItems,
  makeDesktopItem,
  makeShellWrapper,
  wrapGAppsHook3,
  gobject-introspection,
  patchelf,
  mesa,
  # Opt-in Sunbird client mod (plugins / unlocker). Also bypasses the access
  # gate, so the DiscordPhoenixPatcher gate patch is skipped when this is on.
  withSunbird ? false,
  # Access-gate unlock via Vendicated/DiscordPhoenixPatcher (no client mods).
  # Ignored when withSunbird is true.
  withAccessGatePatch ? true,
  # When true, skip autoPatchelf / shell wrapping so buildFHSEnv can run the
  # vendor binary against an FHS lib tree instead.
  forFHSEnv ? false,
}:

let
  applyAccessGatePatch = withAccessGatePatch && !withSunbird;

  pname = "discord-phoenix";
  # Version label from Sunbird's recommended pin (assets.sunbird.tools/discord.json).
  version = "2.0.100825";

  src = fetchurl {
    # Official Discord Phoenix distro (brotli-compressed tar), pinned by Sunbird.
    url = "https://development.dl2.discordapp.net/distro/phoenix/development/linux/x64/2.0.100825/full.distro";
    hash = "sha256-DXwvix5nLvluDtKT46Urf/IEvJfuE2pXh/3+V73aVAI=";
  };

  # Gate patch only — experiments are intentionally not enabled.
  discordPhoenixPatcher = fetchFromGitHub {
    owner = "Vendicated";
    repo = "DiscordPhoenixPatcher";
    rev = "d832927885590c29d9d800a48f1cbb631df428ac";
    hash = "sha256-PZliEFn5HHtSTxA3m9dvXgJ24+jKVfTs97WKnpvyZVE=";
  };

  libphoenix = callPackage ./libphoenix.nix { };
  runtime = callPackage ./runtime.nix { };

  desktopItem = makeDesktopItem {
    name = "com.discord.libdiscord";
    desktopName = "Discord Phoenix";
    genericName = "Instant Messenger";
    comment = "All-in-one voice and text chat for gamers";
    exec = "${pname} %u";
    icon = "com.discord.libdiscord";
    startupWMClass = "com.discord.libdiscord";
    terminal = false;
    startupNotify = true;
    mimeTypes = [ "x-scheme-handler/discord" ];
    categories = [
      "Network"
      "InstantMessaging"
    ];
  };
in
stdenv.mkDerivation {
  inherit pname version src;

  strictDeps = true;
  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  dontWrapGApps = true;
  # FHS consumers need the vendor interpreter and DT_RUNPATH untouched.
  dontFixup = forFHSEnv;

  nativeBuildInputs = [
    brotli
    copyDesktopItems
  ]
  ++ lib.optionals (!forFHSEnv) [
    autoPatchelfHook
    makeShellWrapper
    wrapGAppsHook3
    # So wrapGAppsHook collects typelibs from gtk/pango/appindicator buildInputs.
    gobject-introspection
    patchelf
  ]
  ++ lib.optional applyAccessGatePatch nodejs_24;

  buildInputs = lib.optionals (!forFHSEnv) (
    runtime.linked ++ runtime.dlopen ++ runtime.gstPlugins ++ runtime.gir
  );

  # Keep DT_RUNPATH entries that resolve bundled CEF / module libs via $ORIGIN.
  autoPatchelfFlags = lib.optionals (!forFHSEnv) [ "--preserve-origin" ];

  # dlopen can originate in a shared library (and in LD_PRELOAD'd libphoenix).
  appendRunpaths = lib.optionals (!forFHSEnv) (
    map (pkg: "${lib.getLib pkg}/lib") runtime.dlopen ++ [ "${addDriverRunpath.driverLink}/lib" ]
  );

  desktopItems = [ desktopItem ];

  installPhase = ''
    runHook preInstall

    app="$out/opt/${pname}"
    mkdir -p "$app"
    brotli --decompress < "$src" | tar -x --strip-components=1 -C "$app" files

    # Package 2.0.2 renamed the executable on some arches; keep a stable name.
    host="$app/bin/discord-phoenix"
    if [ ! -x "$host" ]; then
      host="$app/bin/DiscordDevelopment"
      if [ ! -x "$host" ]; then
        echo "discord-phoenix: expected discord-phoenix or DiscordDevelopment in bin/" >&2
        exit 1
      fi
      ln -s DiscordDevelopment "$app/bin/discord-phoenix"
      host="$app/bin/discord-phoenix"
    fi

    ${lib.optionalString applyAccessGatePatch ''
      chmod u+w "$host"
      DISCORD_PHOENIX_PATCHER=${discordPhoenixPatcher} \
        ${lib.getExe nodejs_24} --experimental-strip-types ${./apply-access-gate.mjs} "$host"
    ''}

    ${lib.optionalString (!forFHSEnv) ''
      # From nixpkgs#599792: the sandboxed helper loads OpenH264 from a memfd
      # without a runpath, so libstdc++ must be an explicit DT_NEEDED.
      find "$app" -type f -name discord-openh264-helper \
        -exec patchelf --add-needed libstdc++.so.6 {} +
    ''}

    mkdir -p "$out/bin" "$out/share"
    ln -s "$app/share/doc" "$out/share/doc"
    # Some Phoenix distros (notably older/newer channel builds) omit icons.
    if [ -d "$app/share/icons" ]; then
      cp -r "$app/share/icons" "$out/share/icons"
    fi

    ${lib.optionalString forFHSEnv ''
      # Placeholder so `meta.mainProgram` resolves before the FHS wrapper replaces bin/.
      ln -s "$host" "$out/bin/${pname}"
    ''}

    runHook postInstall
  '';

  preFixup = lib.optionalString (!forFHSEnv) ''
    makeShellWrapper "$out/opt/${pname}/bin/discord-phoenix" "$out/bin/${pname}" \
      --run 'if [[ ! -d ${addDriverRunpath.driverLink}/share/vulkan/icd.d && -z ''${VK_ADD_DRIVER_FILES:-} ]]; then
        export VK_ADD_DRIVER_FILES=${mesa}/share/vulkan/icd.d
      fi' \
      "''${gappsWrapperArgs[@]}" \
      ${lib.optionalString withSunbird "--prefix LD_PRELOAD : ${libphoenix}/lib/libphoenix.so"} \
      --prefix LD_LIBRARY_PATH : ${runtime.libraryPath} \
      --prefix GI_TYPELIB_PATH : ${runtime.giTypelibPath} \
      --set SSL_CERT_FILE ${runtime.sslCertFile} \
      --set NIX_SSL_CERT_FILE ${runtime.sslCertFile} \
      --set CURL_CA_BUNDLE ${runtime.sslCertFile} \
      --suffix PATH : ${lib.makeBinPath runtime.tools}
  '';

  passthru = {
    inherit
      withSunbird
      withAccessGatePatch
      forFHSEnv
      desktopItem
      runtime
      ;
    updateScript = ./update.py;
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
