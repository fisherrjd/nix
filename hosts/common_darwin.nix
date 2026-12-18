{ lib, pkgs, flake, machine-name, ... }:
let
  hostname = machine-name;
  username = flake.fleet.${hostname}.targetUser or flake.fleet.defaults.targetUser;
  common = import ./common.nix { inherit flake machine-name pkgs username; };
  configPath = "/Users/${username}/cfg/hosts/${hostname}/configuration.nix";
in
{
  home-manager.users.${username} = common.jade;

  documentation.enable = false;
  time.timeZone = common.timeZone;

  environment = {
    variables = {
      NIX_HOST = hostname;
      NIXDARWIN_CONFIG = configPath;
    };
    darwinConfig = configPath;
    systemPackages = [ pkgs.openssh ];
    etc = {
      # Override Apple's /etc/ssh/crypto.conf (via 100-macos.conf), which prepends ^ecdh-sha2-nistp256.
      "ssh/ssh_config.d/00-pq.conf".text = ''
        KexAlgorithms ^mlkem768x25519-sha256,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com
      '';
      "ssh/sshd_config.d/00-pq.conf".text = ''
        KexAlgorithms mlkem768x25519-sha256,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com
        Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com
      '';
    };
  };

  users.users.${username} = {
    name = username;
    home = "/Users/${username}";
    openssh.authorizedKeys.keys = common.logins.${hostname};
  };

  system = {
    primaryUser = lib.mkDefault username;
    stateVersion = 4;
    defaults = {
      CustomSystemPreferences = {
        "com.apple.finder" = {
          ShowExternalHardDrivesOnDesktop = true;
          ShowHardDrivesOnDesktop = true;
          ShowMountedServersOnDesktop = true;
          ShowRemovableMediaOnDesktop = true;
          _FXSortFoldersFirst = true;
          # When performing a search, search the current folder by default
          FXDefaultSearchScope = "SCcf";
        };
        "com.apple.desktopservices" = {
          # Avoid creating .DS_Store files on network or USB volumes
          DSDontWriteNetworkStores = true;
          DSDontWriteUSBStores = true;
        };
      };
      NSGlobalDomain = {
        AppleKeyboardUIMode = 3;
        ApplePressAndHoldEnabled = false;
        InitialKeyRepeat = 10;
        KeyRepeat = 1;
        NSAutomaticCapitalizationEnabled = false;
        NSAutomaticDashSubstitutionEnabled = false;
        NSAutomaticPeriodSubstitutionEnabled = false;
        NSAutomaticQuoteSubstitutionEnabled = false;
        NSAutomaticSpellingCorrectionEnabled = false;
        NSNavPanelExpandedStateForSaveMode = true;
        NSNavPanelExpandedStateForSaveMode2 = true;
        _HIHideMenuBar = false;
      };
      screencapture = { location = "/Desktop"; type = "png"; };
      dock = {
        autohide = true;
        mru-spaces = false;
        orientation = "bottom";
        showhidden = true;
        show-recents = false;
      };
      finder = {
        AppleShowAllExtensions = true;
        QuitMenuItem = true;
        FXEnableExtensionChangeWarning = false;
      };

      trackpad = {
        Clicking = true;
        TrackpadThreeFingerDrag = false;
      };
    };
    keyboard = {
      enableKeyMapping = true;
      remapCapsLockToControl = true;
    };
  };

  ids.gids.nixbld = 350;

  nix = common.nix // {
    nixPath = [
      "nixpkgs=${flake.inputs.nixpkgs}"
      "darwin=${common.nix-darwin}"
      "darwin-config=${configPath}"
    ];
  };

  services.openssh.enable = true;

  launchd.user.agents.caffeinate = {
    serviceConfig = {
      Label = "jade.caffeinate";
      ProgramArguments = [ "/usr/bin/caffeinate" "-dims" ];
      RunAtLoad = true;
      KeepAlive = true; # Keeps caffeinate running even if it exits
    };
  };

  programs.bash = {
    enable = true;
    completion.enable = true;
  };
}
