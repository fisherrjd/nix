{ pkgs, machine-name, ... }:
let
  inherit (pkgs.hax) isDarwin;
  isWork = machine-name == "gjallar";

  inherit (import ../../hosts/constants.nix) hosts;
  fleet = import ../../fleet.nix;
  fleetNodes = builtins.removeAttrs fleet [ "defaults" ];
  fleetHosts = pkgs.lib.concatStringsSep " " (
    pkgs.lib.filter (h: h != null) (
      pkgs.lib.mapAttrsToList (_: cfg: cfg.targetHost or null) fleetNodes
    )
  );

  fleetHostBlocks = pkgs.lib.mapAttrs
    (name: cfg: {
      HostName = hosts.${name}.tailscaleIp;
      User = cfg.targetUser or fleet.defaults.targetUser;
      PasswordAuthentication = false;
      StrictHostKeyChecking = "accept-new";
    } // pkgs.lib.optionalAttrs isDarwin {
      XAuthLocation = "/opt/X11/bin/xauth";
    })
    fleetNodes;
in
{
  programs.ssh = {
    enable = true;
    package = if isDarwin then pkgs.openssh else null;
    enableDefaultConfig = false;
    includes = [ "config.d/*" ];
    settings = {
      "*" = {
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
    }
    // fleetHostBlocks
    // pkgs.lib.optionalAttrs (fleetHosts != "") {
      ${fleetHosts} = {
        PasswordAuthentication = false;
        StrictHostKeyChecking = "accept-new";
      };
    }
    // pkgs.lib.optionalAttrs isWork {
      bastion = {
        User = "p3175941";
        IdentityFile = "~/.ssh/id_ed25519";
        PasswordAuthentication = false;
        ProxyCommand = "sh -c 'export AWS_PROFILE=\"it-cloud-shared-services\"; aws ssm start-session --target \"$(aws ec2 describe-instances --filters \"Name=tag:Name,Values=shared-bastion\" \"Name=instance-state-name,Values=running\" --output text --query \"Reservations[*].Instances[0].InstanceId\")\" --document-name AWS-StartSSHSession --parameters \"portNumber=%p\"'";
      };
    };
  };

  home.file.ssh_config_github = {
    target = ".ssh/config.d/github";
    text = pkgs.hax.ssh.github;
  };
}
