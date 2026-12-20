final: _: {
  antigravity-cli-latest = final.callPackage ./antigravity-cli-latest.nix { };
  claude-code-latest = final.callPackage ./claude-code-latest.nix { };
  omlx = final.callPackage ./omlx { };
  sinch-cli = final.callPackage ./sinch-cli.nix { };
}
