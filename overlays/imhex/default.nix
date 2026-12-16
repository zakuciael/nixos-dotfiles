{ lib, ... }:
lib.singleton (
  final: prev:
  let
    # Keep the C++ patch pin independent of Python server updates.
    patchSrc = final.fetchFromGitHub {
      owner = "zakuciael";
      repo = "imhexMCP";
      rev = "74529e2429605e67de70b0c7f1983a8e37651641";
      hash = "sha256-aDKuGuV8ZqYHgJ56HevgiAO8TkSdpheYbfGjzLh27cI=";
    };

    mcpPatch = final.runCommand "imhex-mcp.patch" { } ''
      cd ${patchSrc}/patches
      xargs cat < series-${prev.imhex.version} > "$out"
    '';
  in
  {
    imhex-mcp-server = final.callPackage ./mcp-server.nix { };

    imhex = prev.imhex.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ mcpPatch ];

      passthru = (old.passthru or { }) // {
        mcpServer = final.imhex-mcp-server;
        imhexMcpSrc = final.imhex-mcp-server.src;
      };
    });
  }
)
