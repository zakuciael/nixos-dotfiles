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
      version = "2.44.0";
      sources = rec {
        aarch64-linux = fetch "linux_arm64" "sha256-OfOC3xGT99UGzXrN1yP4Qk46Wp6a1fp9YlMlglUcV+I=" "zip";
        i686-linux = fetch "linux_386" "sha256-SYL4eo7eg3DRuGzhlo1T3Uht2bX0ArF5i6hykoPgdaQ=" "zip";
        x86_64-linux = fetch "linux_amd64" "sha256-D8G8+2TH785JZ0GXLrr+QqO0r/X3Qgt1PKv1kEQl6Es=" "zip";
        aarch64-darwin =
          fetch "apple_universal" "sha256-O+0PmcDcK6fZlc8JfdiImz9WCe/vsbERMAvouDYBp1w="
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
