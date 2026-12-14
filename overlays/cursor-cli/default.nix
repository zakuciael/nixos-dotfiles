{ lib, ... }:
{
  updateScript = "overlays/cursor-cli/update.sh";

  overlays = lib.singleton (
    final: prev:
    let
      sourcesJson = lib.importJSON ./sources.json;
      sources = lib.mapAttrs (_: source: final.fetchurl source) sourcesJson.sources;
    in
    {
      cursor-cli = prev.cursor-cli.overrideAttrs (old: {
        inherit (sourcesJson) version;
        src = sources.${final.stdenv.hostPlatform.system};

        # https://github.com/cursor/cookbook/issues/42
        postInstall = (old.postInstall or "") + ''
          ln -s ../share/cursor-agent/cursorsandbox "$out/bin/cursorsandbox"
        '';

        passthru = old.passthru // {
          inherit sources;
        };
      });
    }
  );
}
