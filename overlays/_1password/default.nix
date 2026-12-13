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
      version = "2.45.0-beta.02";
      sources = rec {
        aarch64-linux = fetch "linux_arm64" "sha256-cF46SvU8VdsTuavWkJzoi/AoZ1V6Mepg9fp3gj7Taoo=" "zip";
        i686-linux = fetch "linux_386" "sha256-LT2tiRNSxMA38/oCYIoicPL+x2HZ6jTv0/pDKeeetto=" "zip";
        x86_64-linux = fetch "linux_amd64" "sha256-hmfq2Lyr6SVRuBPNRMnBb5E6aF+SiP9Fno4534o3d3s=" "zip";
        aarch64-darwin =
          fetch "apple_universal" "sha256-6ao4iVAaUahUvLCZRUAQuXVBViDLDfoJLbOt89bccn8="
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
