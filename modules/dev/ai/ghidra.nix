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
    mkOption
    types
    ;
  cfg = config.modules.dev.ai.ghidra;
in
{
  options.modules.dev.ai.ghidra = {
    enable = mkEnableOption "the Ghidra MCP bridge for AI clients";

    headless = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Install the headless Ghidra MCP launcher and user service.";
      };
      autoStart = mkEnableOption "starting the headless Ghidra MCP service at login";
    };
  };

  config = mkIf (config.modules.dev.ai.enable && cfg.enable) {
    home-manager.users.${username} = {
      home.packages = [
        pkgs.ghidra-mcp-server
      ]
      ++ lib.optional cfg.headless.enable pkgs.ghidra-mcp-headless;

      # Leave the URL unset so the bridge discovers both GUI and headless instances.
      programs.mcp.servers.ghidra = {
        command = getExe pkgs.ghidra-mcp-server;
        args = [
          "--transport"
          "stdio"
        ];
      };

      systemd.user.services.ghidra-mcp-headless = mkIf cfg.headless.enable {
        Unit.Description = "Headless Ghidra MCP server";
        Service = {
          # Without --bind or --port the server listens only on a Unix socket.
          ExecStart = getExe pkgs.ghidra-mcp-headless;
          Restart = "on-failure";
          RestartSec = 5;
        };
        Install.WantedBy = lib.optional cfg.headless.autoStart "default.target";
      };
    };
  };
}
