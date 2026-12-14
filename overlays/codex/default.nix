{ lib, ... }:
{
  updateScript = "overlays/codex/update.sh";

  # Verbatim copy of nixpkgs master's pkgs/by-name/co/codex, synced by update.sh.
  # Newer releases need V8 artifacts from openai/codex, extra build inputs and
  # rebased patches, so a version-only override of the pinned package does not build.
  overlays = lib.singleton (
    final: _: {
      codex = final.callPackage ./package/package.nix { };
    }
  );
}
