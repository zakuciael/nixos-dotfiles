{
  lib,
  pkgs,
  inputs,
  username,
  dotfiles,
  ...
}:
with lib.my;
with lib.my.utils;
let
  colorScheme = inputs.nix-colors.colorSchemes.catppuccin-mocha;
in
{
  imports = [
    ./hardware.nix
    ./networking.nix
  ];

  nix.settings = {
    max-jobs = 6;
    cores = 6;
  };

  # Color theme configuration
  catppuccin.flavor = "mocha";

  # User settings
  home-manager.users."${username}" = {
    # nix-colors color scheme
    inherit colorScheme;
  };

  # Secret management configuration
  sops = {
    age.keyFile = "/home/${username}/.config/sops/age/keys.txt";
    defaultSopsFile = ./secrets.yaml;
    defaultSopsFormat = "yaml";
  };

  modules = {
    hardware = {
      grub = {
        enable = true;
        theme = inputs.distro-grub-themes.nixos-grub-theme;
      };
      layout = {
        enable = true;
        layout = [
          {
            name = "left";
            monitor = {
              xorg = "HDMI-A-1";
              wayland = "HDMI-A-1";
            };
            mode = "1920x1080";
            pos = {
              x = 0;
              y = 60;
            };
            rotate = "left";
            workspaces = mkLayoutWorkspaces [
              4
              5
              6
            ];
            wallpaper = dotfiles.wallpapers.pc."left.png".source;
          }
          {
            name = "main";
            monitor = {
              xorg = "DP-1";
              wayland = "DP-1";
            };
            primary = true;
            mode = "2560x1440@144";
            pos = {
              x = 1080;
              y = 150;
            };
            workspaces = mkLayoutWorkspaces [
              1
              2
              3
            ];
            wallpaper = dotfiles.wallpapers.pc."main.png".source;
          }
          {
            name = "right";
            monitor = {
              xorg = "DP-2";
              wayland = "DP-2";
            };
            mode = "1920x1080@144";
            pos = {
              x = 3640;
              y = 380;
            };
            workspaces = mkLayoutWorkspaces [
              7
              8
              9
            ];
            wallpaper = dotfiles.wallpapers.pc."right.jpg".source;
          }
          {
            name = "tablet";
            monitor = {
              xorg = "DP-3";
              wayland = "DP-3";
            };
            mode = "1920x1080@60.00Hz";
            pos = {
              x = 1400;
              y = -930;
            };
            workspaces = mkLayoutWorkspaces [ 10 ];
            wallpaper = dotfiles.wallpapers.pc."tablet.jpg".source;
          }
        ];
      };
      bluetooth.enable = true;
      graphic-tablet.enable = true;
      printer.enable = true;
      sound.enable = true;
      docker.enable = true;
      yubikey.enable = true;
      peripherals.enable = true;
      corectrl = {
        enable = true;
        overclock = false;
      };
      openrgb.enable = true;
      coolercontrol.enable = true;
    };
    desktop = {
      apps.enable = true;
      sddm = {
        enable = true;
        compositor = "kwin";
      };
      wm.hyprland = {
        enable = true;
        hdr.enable = true;
      };
      gaming = {
        enable = true;
        steam = {
          enable = true;
          vr.enable = true;
        };
        mihoyo.enable = true;
        minecraft.enable = true;
        heroic.enable = true;
        osu.enable = true;
      };
    };
    services = {
      polkit.enable = true;
      gnome-keyring.enable = true;
      wallpaper.enable = true;
      ssh.enable = true;
      input-remapper.enable = true;
      # noisetorch = {
      #   enable = true;
      #   settings = {
      #     device = {
      #       id = "alsa_input.usb-Elgato_Systems_Elgato_Wave_3_BS26M1A01013-00.mono-fallback";
      #       unit = "sys-devices-pci0000:00-0000:00:08.1-0000:2f:00.3-usb3-3\\x2d4-3\\x2d4:1.0-sound-card0-controlC0.device";
      #     };
      #     threshold = 55;
      #   };
      # };
    };
    dev = {
      tools.enable = true;
      kubernetes.enable = true;
      browser.enable = true;
      vscode = {
        enable = true;
        server = true;
      };
      ai = {
        enable = true;
        skills = pkgs.ai-skills;
        projectsDirectory = "/run/media/${username}/Shared/Projects";
        worktreesDirectory = "/run/media/${username}/Shared/Worktrees";
        environmentId = "0d3fe665-4642-4b93-846c-1ffd77aadfc9";
        ghidra.enable = true;
        imhex.enable = true;
      };
      nostale = {
        enable = true;
        installPath = "/media/games/linux/Other/NosTale";
      };
      mitmproxy.enable = true;
      ides = [
        "rust-rover"
      ];
    };
    shell = {
      tmux.enable = true;
      direnv.enable = true;
      starship.enable = true;
      zoxide.enable = true;
      eza.enable = true;
      bat.enable = true;
      tools.enable = true;
    };
  };
}
