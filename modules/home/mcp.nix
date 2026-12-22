# MCP server registry and presets via Home Manager's built-in `programs.mcp`.
# Harnesses (Claude Code, Antigravity) opt into `programs.mcp.servers` in `ai.nix`.
# Enable presets per-host (e.g. `my.mcp.sculta.enable = true;`) or declare
# ad-hoc servers directly under `programs.mcp.servers.<name>`.
{ config, lib, pkgs, ... }:
let
  cfg = config.my.mcp;
in
{
  options.my.mcp = {
    sculta.enable = lib.mkEnableOption "Sculta 3D modeling CLI and sculta-mcp server";
  };

  config = {
    programs.mcp = {
      enable = true;
      servers = lib.optionalAttrs cfg.sculta.enable {
        sculta.command = "${pkgs.jacobi.sculta}/bin/sculta-mcp";
      };
    };

    home.packages = lib.optional cfg.sculta.enable pkgs.jacobi.sculta;
  };
}
