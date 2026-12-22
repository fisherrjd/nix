{ pkgs, flake ? null, machine-name ? "void", home-manager ? null, username }:
let
  inherit (pkgs.hax) isLinux attrIf;
in
{
  imports = [
    ./modules/home/core.nix
    ./modules/home/shell.nix
    ./modules/home/starship.nix
    ./modules/home/cobi.nix
    ./modules/home/git.nix
    ./modules/home/ssh.nix
    ./modules/home/tmux.nix
    ./modules/home/jet.nix
    ./modules/home/packages.nix
    ./modules/home/ai.nix
    ./modules/home/mcp.nix
  ] ++ pkgs.lib.optional isLinux "${flake.inputs.vscode-server}/modules/vscode-server/home.nix";

  _module.args = {
    inherit flake;
    inherit machine-name username home-manager;
  };

  home.file = {
    curlrc = {
      target = ".curlrc";
      text = ''
        --netrc-optional
      '';
    };
    sqliterc = {
      target = ".sqliterc";
      text = ''
        .output /dev/null
        .headers on
        .mode column
        .prompt "> " ". "
        .separator ROW "\n"
        .nullvalue NULL
        .output stdout
      '';
    };
    prettierrc = {
      target = ".prettierrc.js";
      text = builtins.readFile ./files/prettierrc.js;
    };
  };

  ${attrIf isLinux "services"}.vscode-server.enable = isLinux;
}
