{ pkgs, ... }:
{
  users.users.jade.shell = pkgs.bashInteractive;

  # 1. Enable the Homebrew module
  homebrew = {
    enable = true; # turn the module on

    # 2. Where the Homebrew installation lives (only needed if it’s not in /opt/homebrew or /usr/local)
    # homebrewDirectory = "/opt/homebrew";

    # 3. Taps you need
    taps = [ ];

    # 4. Formulae (CLI tools)
    brews = [ ];

    # 5. Casks (GUI apps)
    casks = [
      "blackhole-2ch"
      "visual-studio-code"
      "firefox"
      "discord"
      "webex"
    ];

  };
}
