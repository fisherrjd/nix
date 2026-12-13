# Top-level `flake.fleet` metadata for `jix fleet` (NixOS + nix-darwin).
# targetHost uses Tailscale IPs; buildOnTarget auto-defaults to true cross-OS.
{
  defaults.targetUser = "jade";

  bifrost = {
    targetHost = "100.75.141.86";
    tags = [ "nixos" "server" "cloud" ];
  };

  eldo = {
    targetHost = "100.66.184.28";
    buildOnTarget = true;
    allowLocalDeployment = true;
    tags = [ "nixos" "server" "homelab" ];
  };

  neverland = {
    targetHost = "100.95.169.74";
    allowLocalDeployment = true;
    tags = [ "nixos" "local" ];
  };

  airbook = {
    targetHost = "100.96.151.114";
    allowLocalDeployment = true;
    tags = [ "darwin" "personal" ];
  };

  gjallar = {
    targetHost = "100.114.43.15";
    targetUser = "jadfis";
    allowLocalDeployment = true;
    tags = [ "darwin" "work" ];
  };
}
