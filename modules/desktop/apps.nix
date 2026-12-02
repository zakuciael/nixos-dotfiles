{
  config,
  lib,
  pkgs,
  inputs,
  username,
  ...
}:
with lib;
with builtins;
let
  cfg = config.modules.desktop.apps;
  mkAutostartModules =
    programs:
    builtins.listToAttrs (
      builtins.map (desktop: {
        name = desktop;
        value = {
          autostartPrograms = programs;
        };
      }) (builtins.attrNames config.modules.desktop.wm)
    );
in
{
  options.modules.desktop.apps = {
    enable = mkEnableOption "general desktop applications";
  };

  config = mkIf cfg.enable {
    # Special cases that need to be added to the system pkgs in order to work.
    environment.systemPackages = with pkgs; [
      # GParted doesn't work well when installed as user package.
      gparted

      # Needs to be added as system pkg in order to register the `spice` URL protocol
      virt-viewer
    ];

    home-manager.users.${username} = {
      home.shellAliases.open = "${getBin pkgs.xdg-utils}/bin/xdg-open";

      # Default apps
      xdg.mimeApps = {
        enable = true;
        defaultApplications = {
          "text/html" = "google-chrome.desktop";
          "x-scheme-handler/http" = "google-chrome.desktop";
          "x-scheme-handler/https" = "google-chrome.desktop";
          "x-scheme-handler/about" = "google-chrome.desktop";
          "x-scheme-handler/unknown" = "google-chrome.desktop";

          "image/png" = "org.gnome.eog.desktop";
          "image/jpeg" = "org.gnome.eog.desktop";
          "image/webp" = "org.gnome.eog.desktop;";

          "text/markdown" = "org.gnome.TextEditor.desktop";
          "text/x-log" = "org.gnome.TextEditor.desktop";
          "application/json" = "org.gnome.TextEditor.desktop";
          "text/plain" = "org.gnome.TextEditor.desktop";

          "video/mp4" = "vlc.desktop";
          "video/x-matroska" = "vlc.desktop";
        };
        associations.added = {
          "image/png" = "org.gnome.eog.desktop";
          "image/jpeg" = "org.gnome.eog.desktop";
          "image/webp" = "org.gnome.eog.desktop;";

          "text/markdown" = "org.gnome.TextEditor.desktop";
          "text/x-log" = "org.gnome.TextEditor.desktop";
          "application/json" = "org.gnome.TextEditor.desktop";
          "text/plain" = "org.gnome.TextEditor.desktop";

          "video/mp4" = "vlc.desktop";
          "video/x-matroska" = "vlc.desktop";
        };
      };

      home.packages = with pkgs; [
        # Browser
        inputs.browser-previews.packages.google-chrome

        # Files
        kdePackages.ark

        # Music, Videos, Photos, etc.
        eog
        vlc
        mpv
        gnome-text-editor
        gnome-calculator
        gnome-calendar

        # VPN, Zero-Trust, etc.
        proton-vpn

        # Interactive Videos
        intiface-central

        # Other
        czkawka
        font-manager
        pear-desktop # YouTube Music
        errands
        xclicker
        fluent-reader
        xournalpp
        figma-linux
        nvtopPackages.amd # htop but for GPU
        mission-center # GUI for monitoring resources usage
        drawy # KDE's Infinite whiteboard app
        gradia # Screenshot Tool
        upscaler # Upscale and enhance images
        megasync # Easy automated syncing between your computers and your MEGA Cloud Drive
        frameport # Port games to work with the Steam Frame
        bs-manager # An all-in-one tool that lets you easly manage BeatSaber versions, maps, mods, and even more.
      ];
    };
  };
}
