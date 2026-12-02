{ lib, ... }:
{
  overlays = lib.singleton (
    _final: prev: {
      # SteamRT renamed steam-runtime-launcher-service ? *-srt-launcher-service.
      # Stock BSManager 1.6.0 only greps the old name, so isSteamRunning() is
      # always false on current Linux Steam and it keeps trying to relaunch Steam.
      bs-manager = prev.bs-manager.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [
          ./patches/detect-modern-steamrt-launcher.patch
        ];
      });
    }
  );
}
