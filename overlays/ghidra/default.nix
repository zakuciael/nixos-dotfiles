{ lib, ... }:
lib.singleton (
  final: prev: {
    # Drop this override once nixpkgs ships Ghidra 12.2 with Java 25.
    ghidra-bin = (prev.ghidra-bin.override { openjdk21 = final.openjdk25; }).overrideAttrs (
      attrs: old: {
        version = "12.2";
        versiondate = "20261016";
        src = final.fetchurl {
          url = "https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_${attrs.version}_build/ghidra_${attrs.version}_PUBLIC_${attrs.versiondate}.zip";
          hash = "sha256-LCzXdts8H2oJe6QYkiN4rDZJyt1ehEpvXwiK5iinvmc=";
        };
        nativeBuildInputs = old.nativeBuildInputs ++ [ final.unzip ];
      }
    );
  }
)
