{ lib, pkgs, flake, machine-name, ... }:
let
  hostname = machine-name;
  username = flake.fleet.${hostname}.targetUser or flake.fleet.defaults.targetUser;
  common = import ./common.nix { inherit flake machine-name pkgs username; };
in
{
  inherit (common) nix;

  networking.hostName = hostname;
  environment.variables.NIX_HOST = hostname;

  users.users.${username} = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = common.logins.${hostname};
  };

  security.sudo = common.security.sudo;
  programs.ssh = common.programs.ssh;

  services = {
    tailscale.enable = lib.mkDefault true;
    openssh = common.services.openssh;
  };
}
