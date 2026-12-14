{ lib, ... }:
{
  updateScript = "overlays/code-cursor/update.sh";

  overlays = lib.singleton (
    final: prev:
    let
      inherit (final.stdenv) hostPlatform;

      sourcesJson = lib.importJSON ./sources.json;
      source = final.fetchurl sourcesJson.sources.${hostPlatform.system};

      # Cursor 3.34 turned @vscode/ripgrep into a shim resolving
      # @cursor/ripgrep-<platform>-<arch>, so the bundled rg moved there.
      cursorRipgrep = "@cursor/ripgrep-${hostPlatform.node.platform}-${hostPlatform.node.arch}/bin/rg";
    in
    {
      # Mirrors src/sourceRoot from nixpkgs' code-cursor/package.nix; vscodeVersion
      # there is already capped at 1.121.0, so newer releases need no override for it.
      code-cursor = prev.code-cursor.overrideAttrs (old: {
        inherit (sourcesJson) version;

        src =
          if hostPlatform.isLinux then
            final.appimageTools.extract {
              inherit (old) pname;
              inherit (sourcesJson) version;
              src = source;
            }
          else
            source;

        sourceRoot =
          if hostPlatform.isLinux then
            "${old.pname}-${sourcesJson.version}-extracted/usr/share/cursor"
          else
            "Cursor.app";

        postPatch = lib.replaceStrings [ "@vscode/ripgrep/bin/rg" ] [ cursorRipgrep ] old.postPatch;
      });
    }
  );
}
