# Fleet deployment metadata + option schema for jix fleet (NixOS + nix-darwin).
# targetHost defaults to machine-name; override a host's targetHost if using an IP/alias.
{ lib, machine-name, ... }:
let
  hosts = {
    bifrost = {
      targetUser = "jade";
      buildOnTarget = false;
      tags = [ "nixos" "server" "cloud" ];
    };

    eldo = {
      targetUser = "jade";
      buildOnTarget = true;
      allowLocalDeployment = true;
      tags = [ "nixos" "server" "homelab" ];
    };

    neverland = {
      targetUser = "jade";
      buildOnTarget = false;
      allowLocalDeployment = true;
      tags = [ "nixos" "local" ];
    };

    airbook = {
      targetUser = "jade";
      buildOnTarget = true;
      allowLocalDeployment = true;
      tags = [ "darwin" "personal" ];
    };

    gjallar = {
      targetUser = "jadfis";
      buildOnTarget = true;
      allowLocalDeployment = true;
      tags = [ "darwin" "work" ];
    };
  };
in
{
  options.deployment = {
    targetHost = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = machine-name;
    };
    targetUser = lib.mkOption {
      type = lib.types.str;
      default = "root";
    };
    targetPort = lib.mkOption {
      type = lib.types.nullOr lib.types.port;
      default = null;
    };
    buildOnTarget = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
    tags = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    allowLocalDeployment = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
    privilegeEscalationCommand = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "sudo" "-H" "--" ];
    };
  };

  config.deployment = hosts.${machine-name} or { };
}
