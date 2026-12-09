# This overlay provides more packages and scripts for use in my setup. This is also used in my repo's modified comma, exposing the binaries and scripts in this overlay directly through comma.
final: prev:
let
  inherit (final) git nvd machines;
  inherit (final.jacobi) jix;
  inherit (final.lib) listToAttrs;
  inherit (final.hax) writeBashBinChecked;
  nbuildFn = ''
    nbuild() {
      if [[ "''${HMS_USE_NIX:-0}" != "1" ]]; then
        local out
        if out="$(${jix}/bin/jix build --no-link --print-out-paths --cache "$@")" && [[ -n "$out" ]]; then
          printf '%s\n' "$out"
          return 0
        fi
        echo "jix build failed; falling back to nix build" >&2
      fi
      nix build --no-link --print-out-paths --extra-experimental-features nix-command --extra-experimental-features flakes "$@"
    }
  '';
  _nixos-switch = host: writeBashBinChecked "switch" ''
    set -euo pipefail
    ${nbuildFn}
    toplevel="$(nbuild ~/cfg#nixosConfigurations.${host}.config.system.build.toplevel)"
    switch_action=switch
    if [[ "''${POG_BOOT_ONLY:-}" == "1" ]];then
      switch_action=boot
    fi
    if [[ "$(realpath /run/current-system)" != "$toplevel" || "''${POG_FORCE:-}" == "1" ]];then
      ${nvd}/bin/nvd diff /run/current-system "$toplevel"
      sudo nix-env -p /nix/var/nix/profiles/system --set "$toplevel"
      sudo "$toplevel"/bin/switch-to-configuration "$switch_action"
    fi
  '';
  _darwin-switch = host:
    writeBashBinChecked "switch" ''
      set -euo pipefail
      ${nbuildFn}
      profile=/nix/var/nix/profiles/system
      toplevel="$(nbuild ~/cfg#darwinConfigurations.${host}.system)"
      if [[ "$(realpath "$profile")" != "$toplevel" || "''${POG_FORCE:-}" == "1" ]];then
        ${nvd}/bin/nvd diff "$profile" "$toplevel"
        sudo -H nix-env -p "$profile" --set "$toplevel"
        sudo "$toplevel"/activate
      fi
    '';
in
{
  inherit (import ../hosts/constants.nix) machines;
  hmx = (listToAttrs (map (name: { inherit name; value = _nixos-switch name; }) machines.nixos)) //
    (listToAttrs (map (name: { inherit name; value = _darwin-switch name; }) machines.darwin));
  hms = writeBashBinChecked "hms" ''
    set -euo pipefail
    ${nbuildFn}
    ${git}/bin/git -C ~/cfg/ pull origin main
    "$(nbuild ~/cfg#hmx."$(machine-name)")"/bin/switch
  '';
}
