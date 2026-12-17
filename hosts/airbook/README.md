# Airbook

Personal M1 MacBook Air (`aarch64-darwin`).

## Setup

```bash
# install nix
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | \
  sh -s -- install

# generate ssh key
ssh-keygen -o -a 100 -t ed25519 -C "jade@airbook"

# clone repo
nix-shell -p git
git clone git@github.com:fisherrjd/nix.git ~/cfg
cd ~/cfg

# initial switch (after this, use `hms` or `jix fleet apply --on airbook`)
$(nix --extra-experimental-features 'nix-command flakes' build .#hmx.airbook --no-link --print-out-paths)/bin/switch

# enable tailscale
sudo tailscale up
```

---

## In this directory

### [configuration.nix](./configuration.nix)

Defines the nix-darwin OS configuration for `airbook`. Shared macOS defaults live in [common_darwin.nix](../common_darwin.nix).
