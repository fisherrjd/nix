# Top-level `flake.fleet` metadata for `jix fleet` (NixOS + nix-darwin).
# targetHost defaults to the host name; buildOnTarget auto-defaults to true cross-OS.
{
  defaults.targetUser = "jade";

  bifrost.tags = [ "nixos" "server" "cloud" ];

  eldo = {
    buildOnTarget = true;
    allowLocalDeployment = true;
    tags = [ "nixos" "server" "homelab" ];
  };

  neverland = {
    allowLocalDeployment = true;
    tags = [ "nixos" "local" ];
  };

  airbook = {
    allowLocalDeployment = true;
    tags = [ "darwin" "personal" ];
  };

  gjallar = {
    targetUser = "jadfis";
    allowLocalDeployment = true;
    tags = [ "darwin" "work" ];
  };
}
