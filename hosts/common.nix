{ pkgs, flake, machine-name, username }:
let
  inherit (flake.inputs) home-manager nix-darwin;

  jade = import ../home.nix {
    inherit home-manager flake machine-name pkgs username;
  };
  constants = import ./constants.nix;

  _base_nix_options = ''
    max-jobs = auto
    narinfo-cache-negative-ttl = 10
    extra-experimental-features = nix-command flakes
  '';
  subs = {
    jade = {
      url = "https://fisherrjd.cachix.org";
      key = "fisherrjd.cachix.org-1:21bdYeKCoWN19OGUDTGU41o60gnEsLHY5+tIpEq7w+A=";
    };
    g7c = {
      url = "https://cache.g7c.us";
      key = "cache.g7c.us:dSWpE2B5zK/Fahd7npIQWM4izRnVL+a4LiCAnrjdoFY=";
    };
  };
in
{
  inherit (constants) pubkeys logins;
  inherit home-manager jade nix-darwin pkgs;

  nix = {
    extraOptions = ''
      ${_base_nix_options}
      extra-substituters = ${subs.g7c.url} ${subs.jade.url}
      extra-trusted-public-keys = ${subs.g7c.key} ${subs.jade.key}
    '';
    settings = {
      trusted-users = [ "root" "jade" "jadfis" ];
    };

    gc = {
      automatic = true;
      options = "--delete-older-than 30d";
    } // (if pkgs.stdenv.hostPlatform.isDarwin
    then { interval = { Weekday = 0; Hour = 3; Minute = 0; }; }
    else { dates = "Sun *-*-* 03:00:00"; });

    optimise = {
      automatic = true;
    } // (if pkgs.stdenv.hostPlatform.isDarwin
    then { interval = { Weekday = 0; Hour = 4; Minute = 0; }; }
    else { dates = [ "Sun *-*-* 04:00:00" ]; });
  };

  defaultLocale = "en_US.UTF-8";
  extraLocaleSettings = let utf8 = "en_US.UTF-8"; in
    {
      LC_ADDRESS = utf8;
      LC_IDENTIFICATION = utf8;
      LC_MEASUREMENT = utf8;
      LC_MONETARY = utf8;
      LC_NAME = utf8;
      LC_NUMERIC = utf8;
      LC_PAPER = utf8;
      LC_TELEPHONE = utf8;
      LC_TIME = utf8;
    };

  timeZone = "America/Denver";

  security.sudo = {
    extraRules = [
      {
        users = [ "jade" "jadfis" ];
        commands = [
          {
            command = "ALL";
            options = [ "NOPASSWD" ];
          }
        ];
      }
    ];
    extraConfig = ''
      Defaults env_keep+=NIX_HOST
      Defaults env_keep+=NIXOS_CONFIG
      Defaults env_keep+=NIXDARWIN_CONFIG
    '';
    wheelNeedsPassword = false;
  };
  programs = {
    ssh.extraConfig = pkgs.lib.mkDefault ''
      KexAlgorithms ^mlkem768x25519-sha256,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com
      HostKeyAlgorithms ^ssh-mldsa44-ed25519,ssh-mldsa44-ed25519-cert,ssh-ed25519,ssh-ed25519-cert-v01@openssh.com
    '';
  };
  services = {
    tailscale.enable = true;
    # netdata.enable = true;
    openssh = {
      enable = true;
      hostKeys = pkgs.lib.mkDefault [
        {
          path = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
          type = "mldsa44-ed25519";
        }
        {
          path = "/etc/ssh/ssh_host_ed25519_key";
          type = "ed25519";
        }
      ];
      settings = {
        PermitRootLogin = pkgs.lib.mkDefault "no";
        PasswordAuthentication = false;
        KexAlgorithms = pkgs.lib.mkDefault [
          "mlkem768x25519-sha256"
          "sntrup761x25519-sha512"
          "sntrup761x25519-sha512@openssh.com"
        ];
        Ciphers = [
          "chacha20-poly1305@openssh.com"
          "aes256-gcm@openssh.com"
        ];
        Macs = [
          "hmac-sha2-512-etm@openssh.com"
          "hmac-sha2-256-etm@openssh.com"
          "umac-128-etm@openssh.com"
        ];
        HostKeyAlgorithms = pkgs.lib.mkDefault (pkgs.lib.concatStringsSep "," [
          "ssh-mldsa44-ed25519"
          "ssh-mldsa44-ed25519-cert"
          "ssh-ed25519"
          "ssh-ed25519-cert-v01@openssh.com"
        ]);
        PubkeyAcceptedAlgorithms = pkgs.lib.mkDefault (pkgs.lib.concatStringsSep "," [
          "ssh-mldsa44-ed25519"
          "ssh-mldsa44-ed25519-cert"
          "ssh-ed25519"
          "ssh-ed25519-cert-v01@openssh.com"
          "sk-ssh-ed25519@openssh.com"
          "sk-ssh-ed25519-cert-v01@openssh.com"
        ]);
      };
    };
  };

}
