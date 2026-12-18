# Bifrost

Public edge Caddy reverse proxy (`*.jade.rip`, Google auth via `caddy-security`) and Tailscale exit node, with SSH restricted to `tailscale0`.

## Setup

```bash
# Bootstrap fresh DO droplets with nixos-anywhere if ever recreated.
# generate ssh key, add to github
ssh-keygen -o -a 100 -t ed25519 -C "jade@bifrost"

# clone repo
nix-shell -p git
git clone git@github.com:fisherrjd/nix.git ~/cfg
cd ~/cfg

# deploy and check status via jix fleet
jix fleet eval --on bifrost
jix fleet apply --on bifrost
jix fleet status --on bifrost
```

## Tailscale Exit Node

`hosts/bifrost/configuration.nix` enables `services.tailscale.useRoutingFeatures = "server"` (IPv4 + IPv6 forwarding) and `extraSetFlags = [ "--advertise-exit-node" ]`. After switching, approve `bifrost` as an exit node once in the [Tailscale admin console](https://login.tailscale.com/admin/machines).

---

## In this directory

### [configuration.nix](./configuration.nix)
