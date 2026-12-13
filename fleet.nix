# Top-level `flake.fleet` metadata for `jix fleet` (NixOS + nix-darwin).
# targetHost uses Tailscale IPs; buildOnTarget auto-defaults to true cross-OS.
let
  inherit (import ./hosts/constants.nix) hosts;
in
{
  defaults.targetUser = "jade";

  bifrost = {
    targetHost = hosts.bifrost.tailscaleIp;
    tags = [ "nixos" "server" "cloud" ];
  };

  eldo = {
    targetHost = hosts.eldo.tailscaleIp;
    buildOnTarget = true;
    allowLocalDeployment = true;
    tags = [ "nixos" "server" "homelab" ];
  };

  neverland = {
    targetHost = hosts.neverland.tailscaleIp;
    allowLocalDeployment = true;
    tags = [ "nixos" "local" ];
  };

  airbook = {
    targetHost = hosts.airbook.tailscaleIp;
    allowLocalDeployment = true;
    tags = [ "darwin" "personal" ];
  };

  gjallar = {
    targetHost = hosts.gjallar.tailscaleIp;
    targetUser = "jadfis";
    allowLocalDeployment = true;
    tags = [ "darwin" "work" ];
  };
}
