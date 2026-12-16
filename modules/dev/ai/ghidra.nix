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
  configHome = config.home-manager.users.${username}.xdg.configHome;
  version = pkgs.ghidra-bin.version;
  profileDir = "ghidra/ghidra_${version}_PUBLIC";
in
{
  options.modules.dev.ai.ghidra = {
    enable = mkEnableOption "the Ghidra MCP bridge for AI clients";

    enablePlugin = mkOption {
      type = types.bool;
      default = true;
      description = "Install and enable GhidraMCP in the project window with Unix sockets only. Disabling this option leaves existing preferences unchanged.";
    };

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

      xdg.configFile."${profileDir}/Extensions/GhidraMCP" = mkIf cfg.enablePlugin {
        source = pkgs.ghidra-mcp-extension;
      };

      home.activation.configureGhidraMcp = mkIf cfg.enablePlugin (
        lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          run ${getExe pkgs.python3} ${./ghidra-frontend.py} \
            ${lib.escapeShellArg "${configHome}/${profileDir}/FrontEndTool.xml"} \
            ${version}
        ''
      );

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
