# Gjallar

Work M5 MacBook Pro (Sinch, `aarch64-darwin`, user `jadfis`). Runs the `work` AI profile (`my.ai.profile = "work"`), keeping personal skills and `artifact` excluded.

## Setup

```bash
# install nix
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | \
  sh -s -- install

# generate ssh key, add to github
ssh-keygen -o -a 100 -t ed25519 -C "jade@gjallar"

# clone repo
nix-shell -p git
git clone git@github.com:fisherrjd/nix.git ~/cfg
cd ~/cfg

# initial switch (after this, use `hms` or `jix fleet apply --on gjallar`)
$(nix --extra-experimental-features 'nix-command flakes' build .#hmx.gjallar --no-link --print-out-paths)/bin/switch
```

---

## In this directory

### [configuration.nix](./configuration.nix)

Defines the nix-darwin OS configuration and scheduled launchd jobs for `gjallar`. Shared macOS defaults live in [common_darwin.nix](../common_darwin.nix).
