{ pkgs, lib, machine-name, ... }:
{
  home.packages = with pkgs.jacobi;
    lib.flatten [
      nixup
      jix
      docker_pog_scripts
      k8s_pog_scripts
      aws_pog_scripts
      curl_pog_scripts
      aq
      mica
      (lib.optionals (builtins.elem machine-name [ "eldo" "neverland" ]) [
        sculta
      ])
    ];

}
