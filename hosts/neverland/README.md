# Neverland

Windows NixOS-WSL workstation (`x86_64-linux`) with Docker and NVIDIA GPU support.

## Quick Start

1. Enable WSL if you haven't already:

   ```powershell
   wsl --install --no-distribution
   ```

2. Download `nixos-wsl.tar.gz` from [the latest release](https://github.com/nix-community/NixOS-WSL/releases/latest).

3. Import the tarball into WSL:

   ```powershell
   wsl --import NixOS $env:USERPROFILE\NixOS\ nixos-wsl.tar.gz --version 2 --user jade
   # If re-installing, unregister first: wsl --unregister NixOS
   ```

4. Launch NixOS:

   ```powershell
   wsl -d NixOS
   ```

## Setup

```bash
# generate ssh key, add to github
ssh-keygen -o -a 100 -t ed25519 -C "jade@neverland"

# clone repo
nix-shell -p git
git clone git@github.com:fisherrjd/nix.git ~/cfg
cd ~/cfg

# initial switch (after this, use `hms` or `jix fleet apply --on neverland`)
$(nix --extra-experimental-features 'nix-command flakes' build .#hmx.neverland --no-link --print-out-paths)/bin/switch
```

---

## In this directory

### [configuration.nix](./configuration.nix)

Defines the NixOS-WSL configuration for `neverland`.
