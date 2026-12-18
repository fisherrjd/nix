{ config, pkgs, lib, modulesPath, ... }:
let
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

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ 80 443 ];
    # SSH is Tailscale-only — keeps port 22 invisible to the public internet
    interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [ 22 ];
  };

  users.users.jade.description = "Jade Fisher";

  environment.systemPackages = with pkgs; [
    git
    vim
  ];

  services = {
    tailscale = {
      useRoutingFeatures = "server";
      extraSetFlags = [ "--advertise-exit-node" ];
    };
    openssh.openFirewall = false;
  };

  system.stateVersion = "24.05";
  programs.command-not-found.enable = false;
}
