{ lib, ... }:
let
  inherit (lib) singleton;
in
{
  updateScript = "overlays/_1password/update.sh";

  overlays = singleton (
    final: prev:
    let
      inherit (final) stdenv fetchurl fetchzip;
      inherit (stdenv.hostPlatform) system;

      pname = "1password-cli";
      version = "2.45.0-beta.01";
      sources = rec {
        aarch64-linux = fetch "linux_arm64" "sha256-YGJtctz+exXn75/CMZe+x6G9IrWKSboPFFLQ3A/FOMk=" "zip";
        i686-linux = fetch "linux_386" "sha256-LGzphR+vOQQ80tqMoyw/HVQt5l6DHeaUX+ciMGsd/R4=" "zip";
        x86_64-linux = fetch "linux_amd64" "sha256-mt8BFVRQQR2oLRR6NKIZz0L6So8J5BH+eyy9RUBWCI8=" "zip";
        aarch64-darwin =
          fetch "apple_universal" "sha256-D+lQkujLHSu9ca6/Xxx6HcQ3A2jGL52E4slqpttAHSA="
            "pkg";
        x86_64-darwin = aarch64-darwin;
      };

      platforms = builtins.attrNames sources;

      fetch =
        srcPlatform: hash: extension:
        let
          args = {
            url = "https://cache.agilebits.com/dist/1P/op2/pkg/v${version}/op_${srcPlatform}_v${version}.${extension}";
            inherit hash;
          }
          // lib.optionalAttrs (extension == "zip") { stripRoot = false; };
        in
        if extension == "zip" then fetchzip args else fetchurl args;
    in
    {
      _1password-cli = prev._1password-cli.overrideAttrs {
        inherit pname version;

        src =
          if (builtins.elem system platforms) then
            sources.${system}
          else
            throw "Source for ${pname} is not available for ${system}";
      };

    }
  );
}
