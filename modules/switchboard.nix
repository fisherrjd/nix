# Switchboard is a private repo, so it is fetched here instead of being a flake input:
# only evaluating hosts that import it fetches it (over ssh, or via the CI app token),
# never `nix flake update`.
# Bump: set rev to the new fisherrjd/switchboard-tek main commit.
{ nixpkgs }:
let
  src = builtins.fetchGit {
    url = "ssh://git@github.com/fisherrjd/switchboard-tek.git";
    ref = "main";
    rev = "ac0e959a04939552a4f22170b9d3847c3088490d";
  };
  flake = (import "${src}/flake.nix").outputs {
    self = flake;
    inherit nixpkgs;
  };
in
flake
