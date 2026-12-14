{
  description = "A Super-Duper Invincible Shining Sparkly Magic NixOS Config"; # Credits: Genshin Impact

  nixConfig = {
    extra-experimental-features = [ "pipe-operators" ];
    extra-substituters = [
      "https://cache.thalheim.io"
      "https://ezkea.cachix.org"
      "https://install.determinate.systems"
      "https://vicinae.cachix.org"
      "https://catppuccin.cachix.org"
      "https://cache.zakku.eu"
    ];
    extra-trusted-public-keys = [
      "cache.thalheim.io-1:R7msbosLEZKrxk/lKxf9BTjOOH7Ax3H0Qj0/6wiHOgc="
      "ezkea.cachix.org-1:ioBmUbJTZIKsHmWWXPe1FSFbeVe+afhfgqgTSNd34eI="
      "cache.flakehub.com-3:hJuILl5sVK4iKm86JzgdXW12Y2Hwd5G07qKtHTOcDCM="
      "vicinae.cachix.org-1:1kDrfienkGHPYbkpNj1mWTr7Fm1+zcenzgTizIcI3oc="
      "catppuccin.cachix.org-1:noG/4HkbhJb+lUAdKrph6LaozJvAeEEZj4N732IysmU="
      "cache.zakku.eu-1:X219JrBeYMjhvMb0BXYci2gyAAiOQj4dGizzf+yCVcI="
    ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/*";
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flake-compat.url = "github:edolstra/flake-compat";
    systems.url = "github:nix-systems/default";
    crane.url = "github:ipetkov/crane";
    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.rust-analyzer-src.follows = "";
    };
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-colors = {
      url = "github:misterio77/nix-colors";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    catppuccin = {
      url = "github:catppuccin/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flake-utils = {
      url = "github:numtide/flake-utils";
      inputs.systems.follows = "systems";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    distro-grub-themes = {
      url = "github:AdisonCavani/distro-grub-themes";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    rofi-jetbrains = {
      url = "github:zakuciael/rofi-jetbrains?ref=feat/direnv-support";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        fenix.follows = "fenix";
        crane.follows = "crane";
      };
    };
    nostale-dev-env = {
      url = "github:zakuciael/nostale-dev-env";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    aagl = {
      url = "github:ezKEa/aagl-gtk-on-nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-compat.follows = "flake-compat";
        rust-overlay.follows = "rust-overlay";
      };
    };
    vscode-server = {
      url = "github:nix-community/nixos-vscode-server";
      inputs.flake-parts.follows = "flake-parts";
    };
    disko = {
      url = "github:nix-community/disko/latest";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    onex-explorer = {
      url = "github:zakuciael/OnexExplorer";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake/beta";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };
    _1pass-shell-plugins = {
      url = "github:1Password/shell-plugins";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        systems.follows = "systems";
      };
    };
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    steam-presence = {
      url = "github:JustTemmie/steam-presence";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
    };
    zed-extensions = {
      url = "github:DuskSystems/nix-zed-extensions";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        rust-overlay.follows = "rust-overlay";
      };
    };
    zed-nix-extension = {
      url = "github:zakuciael/zed-nix-extension";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        zed-extensions.follows = "zed-extensions";
      };
    };
    vicinae = {
      url = "github:vicinaehq/vicinae/v0.20.15";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    vicinae-extensions = {
      url = "github:vicinaehq/extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    irminsul = {
      url = "github:zakuciael/irminsul";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        fenix.follows = "fenix";
        crane.follows = "crane";
      };
    };
    browser-previews = {
      url = "github:nix-community/browser-previews";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-utils.follows = "flake-utils";
        systems.follows = "systems";
      };
    };
    # TODO: Remove when https://github.com/nix-community/home-manager/pull/8702 is merged upstream
    home-manager-cursor-agent = {
      url = "github:idjoo/home-manager/cursor-agent";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    waybar = {
      url = "github:Alexays/Waybar";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-compat.follows = "flake-compat";
    };
    niks3 = {
      url = "github:Mic92/niks3";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixbot = {
      url = "github:Mic92/nixbot";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    amethyst-mod-manager = {
      url = "github:ChrisDKN/Amethyst-Mod-Manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hyprwayland-scanner = {
      url = "github:hyprwm/hyprwayland-scanner";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        systems.follows = "systems";
      };
    };
    hyprscreenshot = {
      url = "github:zakuciael/hyprscreenshot";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        systems.follows = "systems";
        aquamarine.inputs.hyprwayland-scanner.follows = "hyprwayland-scanner";
        hyprtoolkit.inputs.hyprwayland-scanner.follows = "hyprwayland-scanner";
      };
    };
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      nixbot,
      ...
    }@flakeInputs:
    let
      system = "x86_64-linux";
      username = "zakuciael";

      pkgs = import nixpkgs {
        inherit system;
        config = {
          allowUnfree = true;
          allowUnsupportedSystem = true;
          # Silence the `x86_64-darwin` deprecation warning.
          allowDeprecatedx86_64Darwin = true;
          permittedInsecurePackages = [
            "openssl-1.1.1w"
          ];
        };

        # Apply input overlays first so local overlays (e.g. waybar checks) can
        # override the final packages those inputs provide.
        overlays = [
          inputs.aagl.overlays.default
          inputs.zed-extensions.overlays.default
          inputs.waybar.overlays.default
        ]
        ++ lib.my.overlays.pkgs;
      };

      inputs = flakeInputs // {
        distro-grub-themes = flakeInputs.distro-grub-themes.packages.${system};
        rofi-jetbrains = flakeInputs.rofi-jetbrains.packages.${system};
        nostale-dev-env = flakeInputs.nostale-dev-env // {
          packages = flakeInputs.nostale-dev-env.packages.${system};
        };
        catppuccin = flakeInputs.catppuccin // {
          homeManagerModule = flakeInputs.catppuccin.homeModules.catppuccin;
          nixosModules = flakeInputs.catppuccin.nixosModules // {
            default = flakeInputs.catppuccin.nixosModules.catppuccin;
          };
        };
        aagl = flakeInputs.aagl // {
          packages = flakeInputs.aagl.packages.${system};
        };
        vscode-server = flakeInputs.vscode-server // {
          homeManagerModule = flakeInputs.vscode-server.homeModules.default;
        };
        disko = flakeInputs.disko // {
          packages = flakeInputs.disko.packages.${system};
        };
        onex-explorer = flakeInputs.onex-explorer // {
          packages = flakeInputs.onex-explorer.packages.${system};
        };
        vicinae = flakeInputs.vicinae // {
          packages = flakeInputs.vicinae.packages.${system};
        };
        vicinae-extensions = flakeInputs.vicinae-extensions // {
          packages = flakeInputs.vicinae-extensions.packages.${system};
        };
        zed-nix-extension = flakeInputs.zed-nix-extension // {
          packages = flakeInputs.zed-nix-extension.packages.${system};
        };
        browser-previews = flakeInputs.browser-previews // {
          packages = flakeInputs.browser-previews.packages.${system};
        };
        waybar = flakeInputs.waybar // {
          packages = flakeInputs.waybar.packages.${system};
        };
        amethyst-mod-manager = flakeInputs.amethyst-mod-manager // {
          packages = flakeInputs.amethyst-mod-manager.packages.${system};
        };
        hyprscreenshot = flakeInputs.hyprscreenshot // {
          packages = flakeInputs.hyprscreenshot.packages.${system};
        };
      };

      lib = nixpkgs.lib.extend (
        _: _: {
          hm = home-manager.lib.hm;
          my = import ./lib {
            inherit
              lib
              pkgs
              inputs
              username
              system
              ;
          };
        }
      );

      configurations =
        let
          inherit (lib.my.hosts) mkHost;
        in
        builtins.readDir ./hosts |> builtins.mapAttrs (name: _: mkHost { inherit name; });

      overlayUpdateEffects = import ./lib/overlay-update-effect.nix {
        inherit lib pkgs nixbot;
      };

      dependabotAutoMergeEffects = import ./lib/dependabot-auto-merge-effect.nix {
        inherit pkgs nixbot;
      };
    in
    {
      nixosConfigurations = configurations;

      checks.${system} =
        (
          configurations
          |> lib.mapAttrs' (
            name: value: {
              name = "nixos-${name}";
              value = value.config.system.build.toplevel;
            }
          )
        )
        // (
          lib.my.overlays.privatePkgNames
          |> map (name: {
            name = "package-${name}";
            value = pkgs.${name};
          })
          |> builtins.listToAttrs
        )
        // (
          lib.my.overlays.overlayPkgNames
          |> map (name: {
            name = "overlay-${builtins.replaceStrings [ "." ] [ "-" ] name}";
            value = lib.getAttrFromPath (lib.splitString "." name) pkgs;
          })
          |> builtins.listToAttrs
        );

      devShells.${system}.default = pkgs.callPackage ./shell.nix { };

      apps.${system} = {
        disko = {
          type = "app";
          program = "${inputs.disko.packages.disko}/bin/disko";
        };
      };

      herculesCI = _: {
        onSchedule = overlayUpdateEffects.mkOnSchedule lib.my.overlays.updaters;
        inherit (overlayUpdateEffects) onPush;
        inherit (dependabotAutoMergeEffects) onEvent;
      };

      inherit pkgs inputs lib;
    };
}
