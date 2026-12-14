{ lib, ... }:
{
  updateScript = "overlays/claude-code/update.sh";

  overlays = lib.singleton (
    _: prev: {
      claude-code = prev.claude-code.override {
        manifest = lib.importJSON ./manifest.zst.json;
      };
    }
  );
}
