# Switchboard is a private repo, so it is fetched here instead of being a flake input:
# only evaluating hosts that import it fetches it (over ssh, or via the CI app token),
# never `nix flake update`.
# Bump: set rev to the new fisherrjd/switchboard-tek main commit.
{ nixpkgs }:
let
  src = builtins.fetchGit {
    url = "ssh://git@github.com/fisherrjd/switchboard-tek.git";
    ref = "main";
    rev = "63daec7c8162adf556c60aa98a74958fe2be5ca4";
  };
  flake = (import "${src}/flake.nix").outputs {
    self = flake;
    inherit nixpkgs;
  };
in
flake
