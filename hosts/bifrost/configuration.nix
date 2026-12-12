{ config, flake, pkgs, machine-name, lib, modulesPath, ... }:
let
  hostname = "bifrost";
  username = "jade";
  common = import ../common.nix { inherit flake machine-name pkgs username; };
  modulesDir = ../../modules/home_configurations;

in
{
  imports =
    lib.optional (builtins.pathExists ./do-userdata.nix) ./do-userdata.nix
    ++ [
      (modulesPath + "/virtualisation/digital-ocean-config.nix")
      (modulesDir + "/starship.nix")
      ../../modules/caddy-config.nix
    ];

  #defining nix tings
  inherit (common) nix;

  age = {
    # decrypt with the ssh host key; jade's key is only for editing (agenix -e)
    identityPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    secrets = {
      caddy = {
        file = ../../secrets/caddy.age;
        owner = "root";
        group = "root";
        mode = "600";
      };
    };
  };

  #define hostname env variable
  environment.variables = {
    NIX_HOST = hostname;
  };
  networking = {
    hostName = hostname;
    firewall = {
      enable = true;
      allowedTCPPorts = [ 80 443 ];
      # SSH is Tailscale-only — keeps port 22 invisible to the public internet
      interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [ 22 ];
    };
  };

  users.users.jade = {
    isNormalUser = true;
    description = "Jade Fisher";
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = common.logins.bifrost;
  };

  security.sudo.wheelNeedsPassword = false;
  environment.systemPackages = with pkgs; [
    git
    vim
  ];
  services = {
    tailscale = {
      enable = true;
      useRoutingFeatures = "server";
      extraSetFlags = [ "--advertise-exit-node" ];
    };
    openssh = common.services.openssh // {
      openFirewall = false;
    };
  };

  system.stateVersion = "24.05";
  programs.command-not-found.enable = false;
  programs.ssh = common.programs.ssh;
}
