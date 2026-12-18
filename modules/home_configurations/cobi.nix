{ pkgs, lib, ... }:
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
    ];

}
