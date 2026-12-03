{ pkgs, ... }:
let
  toml = pkgs.formats.toml { };
in
{
  # jet reads ~/.config/jet/config.toml; every key is in the repo's docs/config.toml.
  xdg.configFile."jet/config.toml".source = toml.generate "jet-config.toml" {
    theme.name = "Grapebox";
    tab-bar.position = "left";

    profiles.eldo.command = "ssh eldo";
    keybinds."ctrl+alt+e" = "new_tab:eldo";

    quake = {
      # macOS defaults to ctrl+grave because ctrl+space is the system's input
      # source shortcut. That shortcut is turned off here, so ctrl+space is free.
      hotkey = "ctrl+space";
      autostart = true;
      # the bottom half of the screen
      y = 0.5;
      height = 0.5;
    };
  };
}
