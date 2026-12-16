{
  config,
  username,
  desktop,
  ...
}:
let
  hmConfig = config.home-manager.users.${username};
  cfg = hmConfig.programs.ghostty;
in
{
  modules.desktop.wm.${desktop}.terminalPackage = cfg.package;

  home-manager.users.${username} = {
    catppuccin.ghostty.enable = true;

    programs = {
      ghostty = {
        enable = true;
        enableBashIntegration = true; # By default enable at least bash integration.
        enableFishIntegration = config.modules.shell.fish.enable;
        installBatSyntax = config.modules.shell.bat.enable;

        settings = {
          # Font settings
          font-size = 11;
          font-family = "JetBrainsMono Nerd Font Mono";

          # Other
          window-decoration = false;
          confirm-close-surface = false;
          async-backend = "epoll"; # Avoid io_uring idle waits showing up as host I/O pressure

          # Keybinds (SUPER = windows, CTRL+ALT = panes, CTRL+SHIFT = tabs)
          keybind = [
            # Panes
            "ctrl+alt+h=new_split:right"
            "ctrl+alt+v=new_split:down"
            "ctrl+alt+w=close_surface"
            "ctrl+alt+z=toggle_split_zoom"
            "ctrl+alt+e=equalize_splits"
            "ctrl+alt+shift+arrow_left=resize_split:left,40"
            "ctrl+alt+shift+arrow_right=resize_split:right,40"
            "ctrl+alt+shift+arrow_up=resize_split:up,40"
            "ctrl+alt+shift+arrow_down=resize_split:down,40"

            # Tabs
            "ctrl+alt+n=prompt_tab_title"
            "ctrl+alt+shift+page_up=move_tab:-1"
            "ctrl+alt+shift+page_down=move_tab:1"

            # Misc
            "ctrl+alt+p=toggle_command_palette"
            "ctrl+alt+k=clear_screen"

            # Defaults shadowed by Hyprland binds
            "ctrl+shift+o=unbind"
            "ctrl+shift+e=unbind"
            "ctrl+shift+p=unbind"
            "ctrl+shift+q=unbind"

            # Let TUIs receive it; SUPER+M already maximizes
            "ctrl+enter=unbind"
          ];
        };
      };
    };
  };
}
