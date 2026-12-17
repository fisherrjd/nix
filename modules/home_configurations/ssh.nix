{ pkgs, lib, ... }:
let
  inherit (pkgs.hax) isDarwin optionalString;

  # macOS needs xauth pointed at the XQuartz location for X11 forwarding.
  macXAuth = optionalString isDarwin ''
    XAuthLocation /opt/X11/bin/xauth
  '';

  fleet = import ../../fleet.nix;
  fleetMachines = builtins.removeAttrs fleet [ "defaults" ];
  defaultUser = fleet.defaults.targetUser;
  fleetNames = lib.attrNames fleetMachines;
  fleetIps = lib.filter (h: h != null) (
    lib.mapAttrsToList (_: cfg: cfg.targetHost or null) fleetMachines
  );
  mkHostBlock = name: cfg:
    let
      isDarwinHost = builtins.elem "darwin" (cfg.tags or [ ]);
    in
    ''
      Host ${name}
        HostName ${cfg.targetHost}
        User ${cfg.targetUser or defaultUser}
        PasswordAuthentication no${optionalString isDarwinHost "\n  ${macXAuth}"}
    '';
in
{
  programs.ssh = {
    enable = true;
    package = if isDarwin then pkgs.openssh else null;
    enableDefaultConfig = false;
    includes = [ "config.d/*" ];
    settings."*" = {
      Compression = true;
      Ciphers = [
        "chacha20-poly1305@openssh.com"
        "aes256-gcm@openssh.com"
        "aes128-gcm@openssh.com"
        "aes256-ctr"
      ];
      KexAlgorithms = [
        "mlkem768x25519-sha256"
        "sntrup761x25519-sha512"
        "sntrup761x25519-sha512@openssh.com"
        "curve25519-sha256"
        "curve25519-sha256@libssh.org"
        "diffie-hellman-group16-sha512"
        "diffie-hellman-group18-sha512"
        "diffie-hellman-group-exchange-sha256"
      ];
      MACs = [
        "hmac-sha2-512-etm@openssh.com"
        "hmac-sha2-256-etm@openssh.com"
        "umac-128-etm@openssh.com"
      ];
      HostKeyAlgorithms = [
        "ssh-mldsa44-ed25519"
        "ssh-mldsa44-ed25519-cert"
        "ssh-ed25519"
        "ssh-ed25519-cert-v01@openssh.com"
        "sk-ssh-ed25519@openssh.com"
        "sk-ssh-ed25519-cert-v01@openssh.com"
        "rsa-sha2-512"
        "rsa-sha2-256"
      ];
      PubkeyAcceptedAlgorithms = [
        "ssh-mldsa44-ed25519"
        "ssh-mldsa44-ed25519-cert"
        "ssh-ed25519"
        "ssh-ed25519-cert-v01@openssh.com"
        "sk-ssh-ed25519@openssh.com"
        "sk-ssh-ed25519-cert-v01@openssh.com"
        "rsa-sha2-512"
        "rsa-sha2-256"
      ];
    };
    extraConfig = ''
      ${lib.concatStringsSep "\n" (lib.mapAttrsToList mkHostBlock fleetMachines)}
      Host ${lib.concatStringsSep " " (fleetNames ++ fleetIps)}
        StrictHostKeyChecking accept-new
    '';
  };

  home.file.ssh_config_github = {
    target = ".ssh/config.d/github";
    text = pkgs.hax.ssh.github;
  };
}
