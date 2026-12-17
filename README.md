# Jade's Nix Fleet

Declarative NixOS, nix-darwin, and Home Manager configurations for personal and work machines.

## Fleet

| Host | OS | User | Role |
| --- | --- | --- | --- |
| [`eldo`](hosts/eldo/README.md) | NixOS (`x86_64-linux`) | `jade` | Homelab server (k3s, Postgres/TimescaleDB, `factory`, `modelRouter`, monitoring, Minecraft) |
| [`bifrost`](hosts/bifrost/README.md) | NixOS (`x86_64-linux`) | `jade` | DigitalOcean edge Caddy reverse proxy (`*.jade.rip`) & Tailscale exit node |
| [`neverland`](hosts/neverland/README.md) | NixOS-WSL (`x86_64-linux`) | `jade` | Windows WSL workstation |
| [`airbook`](hosts/airbook/README.md) | macOS (`aarch64-darwin`) | `jade` | Personal M1 MacBook Air |
| [`gjallar`](hosts/gjallar/README.md) | macOS (`aarch64-darwin`) | `jadfis` | Work M5 MacBook Pro (segregated `work` AI profile) |

## Common Commands

```bash
# Apply updates on the current host (pulls origin/main and switches)
hms

# Fleet evaluation, deployment, and status via jix
jix fleet eval --on <host>
jix fleet apply --on <host>
jix fleet status

# Format and lint
nixpkgs-fmt --check .
statix check .
```

## Repo Layout

```text
flake.nix / fleet.nix / home.nix / overlays.nix   Flake entry point, jix fleet topology, Home Manager root, overlay list
hosts/                                            Per-host configs, common.nix, common_nixos.nix, common_darwin.nix, constants.nix
overlays/                                         Custom overlays (hax.nix, hms.nix, pog/refresh.nix)
modules/
  nixos/                                          NixOS modules (caddy-config, monitoring + dashboards, obsidian-autocommit)
  home/                                           Home Manager modules (shell, git, ssh, tmux, ai, packages, ...)
packages/                                         Custom derivations (claude-code-latest, antigravity-cli-latest, sinch-cli)
files/                                            Static dotfiles referenced by Home Manager (prettierrc.js, fd-ignore)
ai/                                               AI agent skills (shared/ and personal/)
secrets/                                          Agenix-encrypted server secrets and key mapping
```
