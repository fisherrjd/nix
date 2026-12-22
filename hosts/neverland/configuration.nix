{ lib, flake, pkgs, config, machine-name, ... }:
let
  username = "jade";
  common = import ../common.nix { inherit flake machine-name pkgs username; };
in
{
  imports = [
    flake.inputs.nixos-wsl.nixosModules.wsl
  ];

  boot.tmp.useTmpfs = true;

  wsl = {
    enable = true;
    defaultUser = "jade";
    startMenuLaunchers = true;
    useWindowsDriver = true;
    wslConf.automount.root = "/mnt";
  };
  users.users.jade = {
    description = "jade";
    extraGroups = [ "networkmanager" "docker" ];
  };

  services.xserver.videoDrivers = [ "nvidia" ];

  virtualisation.docker = {
    enable = true;
  };

  hardware = {
    graphics = {
      enable = true;
      enable32Bit = true;
    };
    nvidia = {
      open = false;
      package = config.boot.kernelPackages.nvidiaPackages.stable;
    };
  };

  home-manager.users.jade = {
    imports = [ common.jade ];
    my.mcp.sculta.enable = true;
  };
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  programs = {
    command-not-found.enable = false;
    nix-ld.enable = true;
  };

  system.stateVersion = "22.05";
}
