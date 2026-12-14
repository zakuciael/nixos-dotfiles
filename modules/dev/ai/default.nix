{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    getExe
    getExe'
    types
    ;
  inherit (lib.hm) dag;

  cfg = config.modules.dev.ai;
  configHome = config.home-manager.users.${username}.xdg.configHome;

  # Used when `projectsDirectory` is unavailable so ~/.t3/projects stays writable.
  projectsFallbackDir = "/home/${username}/Projects";

  linkT3Projects = pkgs.writeShellScript "link-t3-projects" ''
    set -euo pipefail
    projects=${lib.escapeShellArg cfg.projectsDirectory}
    fallback=${lib.escapeShellArg projectsFallbackDir}
    target="$HOME/.t3/projects"

    mkdir -p "$HOME/.t3" "$fallback"
    if [ -d "$projects" ]; then
      ln -sfn "$projects" "$target"
    else
      ln -sfn "$fallback" "$target"
    fi
  '';
in
{
  options.modules.dev.ai = {
    enable = mkEnableOption "AI tooling";

    projectsDirectory = mkOption {
      type = types.str;
      example = "/home/${username}/Projects";
      description = ''
        Absolute path used as t3code's project base (`addProjectBaseDirectory`)
        and as the preferred `~/.t3/projects` target when that directory exists.
      '';
    };

    worktreesDirectory = mkOption {
      type = types.str;
      example = "/home/${username}/Worktrees";
      description = ''
        Absolute path used as t3code's worktrees directory (`worktreesDirectory`).
      '';
    };
  };

  config = mkIf cfg.enable {
    networking.firewall.allowedTCPPorts = [ 3773 ];

    home-manager.users.${username} = { config, ... }: {
      home = {
        packages = with pkgs; [
          opencode-desktop
          skills
          postplan
          claude-real-video
          imhex-mcp-server
        ];

        # Seed the local fallback directory for `linkT3Projects`.
        file."Projects/.keep".text = "";
      };

      # Point ~/.t3/projects at `projectsDirectory` when present, otherwise
      # at the local fallback so t3code can still write projects.
      home.activation.linkT3Projects = dag.entryAfter [ "writeBoundary" ] ''
        run ${linkT3Projects}
      '';

      systemd.user = {
        services.t3-projects-link = {
          Unit.Description = "Link ~/.t3/projects to modules.dev.ai.projectsDirectory or local fallback";
          Service = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = "${linkT3Projects}";
          };
          Install.WantedBy = [ "default.target" ];
        };

        paths.t3-projects-link = {
          Unit.Description = "Re-link ~/.t3/projects when projectsDirectory appears or media mounts change";
          Path = {
            PathExists = cfg.projectsDirectory;
            PathChanged = "/run/media/${username}";
          };
          Install.WantedBy = [ "default.target" ];
        };
      };

      # Global shortcut for `t3code` capture window
      wayland.windowManager.hyprland.settings.bind =
        let
          inherit (lib.my.utils.hypr)
            dsp
            mkBind
            ;
        in
        [
          (mkBind "CTRL + SHIFT + 2" (dsp.global "com.t3tools.T3Code:capture-window"))
        ];

      # Declarative `t3code://` handler so OAuth/Connect callbacks survive
      # home-manager mimeapps.list regeneration (runtime xdg-mime default does not).
      xdg = {
        mimeApps = {
          defaultApplications = {
            "x-scheme-handler/t3code" = [ "t3code.desktop" ];
          };
          associations.added = {
            "x-scheme-handler/t3code" = [ "t3code.desktop" ];
          };
        };

        # Cursor's local SDK prefers $XDG_CONFIG_HOME/cursor/cli-config.json when
        # XDG is set; programs.cursor-agent only merges into ~/.cursor. Generate
        # the XDG file from the same settings the cursor-agent module uses.
        configFile."cursor/cli-config.json".text = builtins.toJSON (
          { version = 1; } // config.programs.cursor-agent.settings
        );
      };

      programs = {
        mcp = {
          enable = true;
          servers = {
            imhex = {
              command = getExe pkgs.imhex-mcp-server;
            };
            crv = {
              command = getExe' pkgs.claude-real-video "crv-mcp";
            };
          };
        };

        opencode = {
          enable = true;
          enableMcpIntegration = true;
        };
        claude-code = {
          enable = true;
          enableMcpIntegration = true;
          configDir = "${configHome}/claude";
        };
        codex = {
          enable = true;
          enableMcpIntegration = true;
        };
        cursor = {
          enable = true;
          profiles.default.enableMcpIntegration = true;
        };
        cursor-agent = {
          enable = true;
          enableMcpIntegration = true;
          settings.attribution = {
            attributeCommitsToAgent = false;
            attributePRsToAgent = false;
          };
        };
        t3code = {
          enable = true;
          package = pkgs.t3code.override {
            enableClaude = true;
            enableCodex = true;
            enableCursor = true;
            enableCursorCli = true;
            enableGitHub = true;
            enableGit = true;
            enableResourceMonitor = true;
          };

          mutableClientSettings = true;
          mutableKeybindings = true;
          mutableUserSettings = true;

          keybindings = [
            {
              key = "alt+f12";
              command = "terminal.toggle";
            }
            {
              key = "shift+f10";
              command = "script.run-app.run";
            }
          ];

          clientSettings = {
            notificationMode = "notifications";
            inAppNotificationsEnabled = true;
            confirmThreadArchive = true;
            confirmThreadDelete = true;
            diffFilesCollapsed = false;
            diffIgnoreWhitespace = true;
            environmentIdentificationMode = "artwork";
            glassOpacity = 80;
            fontSizeInterface = 17;
            fontSizePrompt = 14;
            fontSizeCode = 14;
            fontSizeTerminal = 12;
            fontFamilyCode = "JetBrainsMono Nerd Font Mono";
            fontFamilyComposer = "";
            fontFamilySans = "";
            fontFamilyTerminal = "";
            fontSmoothing = true;

            sidebarProjectGroupingMode = "repository";
            timestampFormat = "24-hour";
            wordWrap = true;
            mathRenderingEnabled = true;

            usageLimitsShowUsed = true;
            confirmTerminalClose = false;
            persistComposerContextStrip = true;
            boringSidebarEnabled = true;
            sidebarWorkingShelfEnabled = false;
            threadPopoutWindowsEnabled = true;
            threadDetailsItems = {
              tasks = true;
              context = true;
              machineLoad = true;
              servers = false;
            };

            browserRecordingShowKeyPresses = true;
            browserRecordingShowMousePresses = true;
            browserSearchEngine = "custom";
            browserCustomSearchUrl = "https://flashbang.tech/?q=%s";

            snapShotEnabled = true;

          };

          userSettings = {
            enableProviderUpdateChecks = false;
            requireConnectDeviceApproval = true;
            defaultAutoPull = true;
            removeAgentCreditsOnMerge = true;
            branchNamingMode = "semantic";
            environmentIcon = "linux";
            projectSettingsFolded = true;
            idleCompaction = "onReturn";
            pullRequestMergeMethod = "squash";
            sidebarAutoSettleAfterDays = 3;
            sidebarAutoSettleKeepPullRequests = true;
            threadGroupsEnabled = true;
            backgroundCompactionEnabled = true;
            mcpGatewayEnabled = true;
            automaticGitFetchInterval = 15000;
            providerHealthRefreshInterval = 60000;
            backgroundActivityProfile = "performance";
            backgroundActivity = {
              schemaVersion = 1;
              profile = "performance";
              overrides = { };
            };
            addProjectBaseDirectory = cfg.projectsDirectory;
            worktreesDirectory = cfg.worktreesDirectory;
            defaultModelSelection = {
              instanceId = "cursor";
              model = "default";
            };
            textGenerationModelSelection = {
              instanceId = "cursor";
              model = "default";
            };
            storageCleanup = {
              worktreeAfterDays = 8;
              worktreeOnMerge = true;
              worktreeOnDelete = true;
              worktreeUnchanged = true;
              browserArtifactsAfterDays = 3;
              logsAfterDays = 3;
            };
            sourceControlWritingStyle.mode = "conventional_commits";

            favorites =
              (
                [
                  "default"
                  "composer-2.5"
                  "grok-4.6"
                ]
                |> map (model: {
                  provider = "cursor";
                  inherit model;
                })
              )
              ++ [
                {
                  provider = "claudeAgent";
                  model = "claude-opus-5-5";
                }
              ];
            providerModelPreferences = {
              claudeAgent = {
                hiddenModels = [
                  "claude-opus-4-6"
                  "claude-opus-4-5"
                  "claude-haiku-4-5"
                  "claude-haiku-5-5"
                  "claude-sonnet-4-6"
                  "claude-sonnet-5"
                  "claude-opus-4-7"
                  "claude-opus-4-8"
                  "claude-opus-5"
                  "claude-fable-5"
                  "claude-fable-5-1"
                  "claude-sonnet-5-5"
                ];
                modelOrder = [ ];
              };
              codex = {
                hiddenModels = [
                  "gpt-6.1-terra"
                  "gpt-6-astra"
                  "gpt-6-sol"
                  "gpt-6-luna"
                  "gpt-5.6-luna"
                  "gpt-6.1-sol"
                ];
                modelOrder = [ ];
              };
              cursor = {
                hiddenModels = [
                  "grok-4.7"
                  "claude-opus-5-5"
                  "claude-opus-5"
                  "claude-opus-4-8"
                  "gemini-4-neon"
                  "gpt-6.2-sol"
                  "gpt-6.1-sol"
                  "gpt-6-sol"
                  "gemini-4-carbon"
                  "gemini-4-hydrogen"
                  "gemini-4-argon"
                  "gpt-5.6-sol"
                  "gpt-5.5"
                  "claude-fable-5-2"
                  "gpt-6.3-astra"
                  "gpt-6.2-astra"
                  "gpt-6-astra"
                  "claude-fable-5-1"
                  "claude-fable-5"
                  "grok-4.5"
                  "gemini-3.8-flash"
                  "muse-spark-1.3"
                  "gpt-6.1-terra"
                  "gpt-5.6-terra"
                  "claude-sonnet-5-5"
                  "muse-wonder-1.0"
                  "claude-sonnet-5"
                  "claude-sonnet-4-6"
                  "gpt-5.3-codex"
                  "claude-opus-4-7"
                  "gpt-5.4"
                  "claude-opus-4-6"
                  "claude-opus-4-5"
                  "gpt-5.2"
                  "gpt-6-luna"
                  "gpt-5.6-luna"
                  "gemini-3.1-pro"
                  "gpt-5.4-mini"
                  "gpt-5.4-nano"
                  "claude-haiku-5-5"
                  "claude-haiku-4-5"
                  "gpt-5.1"
                  "gemini-3-flash"
                  "gemini-3.5-flash"
                  "claude-sonnet-4"
                  "gemini-2.5-flash"
                  "kimi-k3"
                  "kimi-k2.7-code"
                  "glm-5.2"
                  "glm-5p3"
                  "glm-5p3-flash"
                  "deepseek-v41-flash-1017"
                  "muse-ember-1.1"
                ];
                modelOrder = [ ];
              };
            };
            providerInstances = {
              codex.enabled = true;
              claudeAgent.enabled = true;
              grok.enabled = false;
              cursor = {
                enabled = true;
                config.binaryPath = "cursor-agent";
                accentColor = "#dc2626";
              };
            };
          };
        };
      };
    };
  };
}
