# Central jix fleet deployment metadata (wired into flake.nix for NixOS + nix-darwin).
# targetHost defaults to the host key name via modules/deployment.nix; override here if using an IP/alias.
{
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
}
