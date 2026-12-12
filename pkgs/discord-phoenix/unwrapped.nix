{
  lib,
  stdenv,
  callPackage,
  fetchurl,
  brotli,
  autoPatchelfHook,
  addDriverRunpath,
  copyDesktopItems,
  makeDesktopItem,
  makeShellWrapper,
  wrapGAppsHook3,
  gobject-introspection,
  patchelf,
  mesa,
  # Discord Phoenix release channel pinned in sources.json.
  channel ? "stable",
  # When true, skip autoPatchelf / shell wrapping so buildFHSEnv can run the
  # vendor binary against an FHS lib tree instead.
  forFHSEnv ? false,
}:

let
  sources = lib.importJSON ./sources.json;
  channels = builtins.attrNames sources;
  hostSystem = stdenv.hostPlatform.system;

  channelSources =
    sources.${channel} or (throw ''
      discord-phoenix: unknown channel "${channel}"; expected one of: ${lib.concatStringsSep ", " channels}
    '');

  source =
    channelSources.${hostSystem}
      or (throw "discord-phoenix: unsupported system ${hostSystem} for channel ${channel}");

  pname = "discord-phoenix";
  inherit (source) version;

  src = fetchurl {
    inherit (source) url hash;
    name = "${pname}-${channel}-${version}-${hostSystem}.distro";
  };

  runtime = callPackage ./runtime.nix { };

  desktopItem = makeDesktopItem {
    name = "com.discord.libdiscord";
    desktopName =
      if channel == "stable" then "Discord Phoenix" else "Discord Phoenix (${channel})";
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
    gobject-introspection
    patchelf
  ];

  buildInputs = lib.optionals (!forFHSEnv) (
    runtime.linked ++ runtime.dlopen ++ runtime.gstPlugins
  );

  # Keep DT_RUNPATH entries that resolve bundled CEF / module libs via $ORIGIN.
  autoPatchelfFlags = lib.optionals (!forFHSEnv) [ "--preserve-origin" ];

  appendRunpaths = lib.optionals (!forFHSEnv) (
    map (pkg: "${lib.getLib pkg}/lib") runtime.dlopen ++ [ "${addDriverRunpath.driverLink}/lib" ]
  );

  desktopItems = [ desktopItem ];

  installPhase = ''
    runHook preInstall

    app="$out/opt/${pname}"
    mkdir -p "$app"
    brotli --decompress < "$src" | tar -x --strip-components=1 -C "$app" files

    # Package layout differs by arch / channel; keep a stable wrapper name.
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

    ${lib.optionalString (!forFHSEnv) ''
      # The sandboxed helper loads OpenH264 from a memfd without a runpath,
      # so libstdc++ must be an explicit DT_NEEDED.
      find "$app" -type f -name discord-openh264-helper \
        -exec patchelf --add-needed libstdc++.so.6 {} +
    ''}

    mkdir -p "$out/bin" "$out/share"
    ln -s "$app/share/doc" "$out/share/doc"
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
      --prefix LD_LIBRARY_PATH : ${runtime.libraryPath} \
      --set SSL_CERT_FILE ${runtime.sslCertFile} \
      --set NIX_SSL_CERT_FILE ${runtime.sslCertFile} \
      --set CURL_CA_BUNDLE ${runtime.sslCertFile} \
      --suffix PATH : ${lib.makeBinPath runtime.tools}
  '';

  passthru = {
    inherit
      channel
      forFHSEnv
      desktopItem
      runtime
      ;
    updateScript = ./update.py;
  };

  meta = {
    description = "Discord's native Rust client (${channel})";
    homepage = "https://discord.com/";
    downloadPage = "https://discord.com/download";
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    mainProgram = pname;
    platforms = builtins.attrNames channelSources;
  };
}
