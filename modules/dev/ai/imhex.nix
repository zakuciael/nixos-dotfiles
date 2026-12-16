{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  inherit (lib)
    getExe
    mkEnableOption
    mkIf
    ;
  cfg = config.modules.dev.ai.imhex;
in
{
  options.modules.dev.ai.imhex = {
    enable = mkEnableOption "the ImHex MCP server for AI clients";
  };

  config = mkIf (config.modules.dev.ai.enable && cfg.enable) {
    home-manager.users.${username} = {
      home.packages = [ pkgs.imhex-mcp-server ];

      programs.mcp.servers.imhex.command = getExe pkgs.imhex-mcp-server;
    };
  };
}
