{ lib, ... }:
let
  inherit (lib) genAttrs singleton makeOverridable;
  sources = lib.importJSON ./sources.json;

  # Linux binaryName / sources.json branch for each package attr.
  variants = {
    discord = {
      binaryName = "Discord";
      source = sources.linux-stable;
    };
    discord-ptb = {
      binaryName = "DiscordPTB";
      source = sources.linux-ptb;
    };
    discord-canary = {
      binaryName = "DiscordCanary";
      source = sources.linux-canary;
    };
    discord-development = {
      binaryName = "DiscordDevelopment";
      source = sources.linux-development;
    };
  };
in
# Ports from nixpkgs (ahead of the flake pin):
# - #535418: writable modules so MediaPipe O_RDWR blur / virtual backgrounds work
# - #580650: stage the whole modules tree (not per-module store symlinks) so
#   Discord's native module boundary check sees one real path
# - #582846 + #580650: always SKIP_MODULE_UPDATE; preserve settings.json mode
# - local: --disable-gpu-sandbox (FHS bwrap + Chromium GPU sandbox SIGTRAPs)
{
  updateScript = "overlays/discord/update.py";

  packages = builtins.attrNames variants;

  overlays = singleton (
    final: prev:
    let
      inherit (final) writeShellScript runCommand python3;

      mkDisableBreakingUpdates =
        binaryName:
        runCommand "disable-breaking-updates.py"
          {
            pythonInterpreter = python3.interpreter;
            configDirName = lib.toLower binaryName;
            meta.mainProgram = "disable-breaking-updates.py";
          }
          ''
            mkdir -p $out/bin
            cp ${./disable-breaking-updates.py} $out/bin/disable-breaking-updates.py
            substituteAllInPlace $out/bin/disable-breaking-updates.py
            chmod +x $out/bin/disable-breaking-updates.py
          '';

      # Whole-tree writable copy, reused until the store modules path changes.
      # installed.json / pending are written here because older nixpkgs does not
      # bake them into the store modules dir (#580650).
      mkStageModules =
        {
          binaryName,
          version,
          moduleManifest,
        }:
        writeShellScript "discord-stage-modules" ''
          store_modules="$1"
          config_dir="''${DISCORD_USER_DATA_DIR-''${XDG_CONFIG_HOME:-$HOME/.config}}/${lib.toLower binaryName}"
          modules_dir="$config_dir/${version}/modules"
          stamp="$modules_dir.nix-store-path"
          if [ -d "$modules_dir" ] && [ ! -L "$modules_dir" ] \
            && [ "$(cat "$stamp" 2>/dev/null)" = "$store_modules" ]; then
            exit 0
          fi
          rm -rf "$modules_dir" "$modules_dir.tmp" "$stamp"
          mkdir -p "$(dirname "$modules_dir")"
          cp -R "$store_modules" "$modules_dir.tmp"
          chmod -R u+w "$modules_dir.tmp"
          mkdir -p "$modules_dir.tmp/pending" \
            "$modules_dir.tmp/discord_krisp/KMS/logs"
          printf '%s\n' ${lib.escapeShellArg moduleManifest} > "$modules_dir.tmp/installed.json"
          mv "$modules_dir.tmp" "$modules_dir"
          printf '%s\n' "$store_modules" > "$stamp"
        '';
    in
    # Override via prev.discord (not prev.${name}): callPackage wires
    # discord-canary/ptb/development to final.discord, so .override on those
    # attrs would re-enter this overlay's discord and pick up the wrong source.
    genAttrs (builtins.attrNames variants) (
      name:
      makeOverridable (
        args:
        let
          inherit (variants.${name}) binaryName;
          source = args.source or variants.${name}.source;
          commandLineArgs = lib.concatStringsSep " " (
            lib.filter (s: s != "") [
              "--disable-gpu-sandbox"
              (args.commandLineArgs or "")
            ]
          );
          pkg = prev.discord.override (
            (builtins.removeAttrs args [
              "source"
              "commandLineArgs"
            ])
            // {
              pname = name;
              inherit source commandLineArgs;
            }
          );
          unwrapped = pkg.unwrappedDiscord or pkg;
          moduleManifest = builtins.toJSON (
            lib.mapAttrs (_: mod: { installedVersion = mod; }) pkg.passthru.moduleVersions
          );
          stageModules = mkStageModules {
            inherit binaryName moduleManifest;
            inherit (unwrapped) version;
          };
          disableBreakingUpdates = mkDisableBreakingUpdates binaryName;

          # stageModules / disableBreakingUpdates live on both the drv attr
          # (wrapProgram via finalAttrs) and passthru.
          patchedUnwrapped = unwrapped.overrideAttrs (old: {
            inherit stageModules disableBreakingUpdates;
            passthru = (old.passthru or { }) // {
              inherit stageModules disableBreakingUpdates;
            };

            nativeBuildInputs = old.nativeBuildInputs ++ [ final.jq ];
            postInstall = (old.postInstall or "") + ''
              for app in $out/opt/*/; do
                jq --arg root "''${app}modules" '. + { disableUpdater: true, localModulesRoot: $root }' \
                  "$app/resources/build_info.json" > build_info.json
                install -m444 build_info.json "$app/resources/build_info.json"
              done
            '';
          });
        in
        if pkg.passthru ? fhsenv then
          (pkg.override { unwrappedDiscord = patchedUnwrapped; }).overrideAttrs (old: {
            passthru = old.passthru // {
              inherit stageModules disableBreakingUpdates;
              unwrappedDiscord = patchedUnwrapped;
            };
          })
        else
          patchedUnwrapped
      ) { }
    )
  );
}
