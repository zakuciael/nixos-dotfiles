{
  lib,
  pkgs,
  inputs,
  username,
  ...
}:
{
  home-manager.users.${username} =
    let
      inherit (lib) getExe;
      inherit (lib.my.utils.hypr) mkBind withMod dsp;

      package = inputs.hyprscreenshot.packages.default;
    in
    {
      home.packages = [ package ];

      # Add keybinds to Hyprland
      wayland.windowManager.hyprland.settings.bind = [
        (mkBind "Print" (dsp.exec "${getExe package} --notify"))
      ];
    };
}
