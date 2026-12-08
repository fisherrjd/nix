---
name: homelab-ops
description: Read-only diagnostic playbook for Jade's personal homelab (`eldo`, `bifrost`, `neverland`, `airbook`) managed in `fisherrjd/nix`. Use when inspecting k3s pods, systemd services, Caddy routes on `bifrost`, or agenix/Nix build state.
---

# homelab-ops: personal infrastructure diagnostics

All host definitions live in `~/cfg`:
- `hosts/eldo/configuration.nix` — k3s server, Postgres/TimescaleDB, `factory`, `modelRouter`, `ntfy-sh`, `litellm`, `openwebui`, `n8n`
- `hosts/bifrost/configuration.nix` + `modules/caddy-config.nix` — public edge Caddy (`*.jade.rip`, `caddy-security` Google auth)
- `hosts/neverland/configuration.nix` — NixOS-WSL dev host
- `hosts/airbook/configuration.nix` — personal macOS dev host
- `secrets/secrets.nix` — agenix keys (`default` = `eldo`, `airbook`, `neverland` + host keys)

## Safe read-only checks

```sh
# Local Nix / flake / home health
ai-doctor
nix flake check path:~/cfg --no-build

# Systemd & container status (on eldo)
systemctl status k3s ntfy-sh --no-pager
sudo podman ps --format "table {{.Names}}\t{{.Status}}"

# k3s workloads (on eldo)
kubectl get pods -A
kubectl get svc -A

# Caddy routes & status (on bifrost)
systemctl status caddy --no-pager
```

## Guardrails

- **Never** restart, stop, or disable production systemd units, k3s deployments, or `podman` containers without explicit user confirmation.
- **Never** edit or re-encrypt `secrets/*.age` without explicit approval.
- **Never** run `hms` or `switch-to-configuration` unless asked; prefer `nix build` / `nix eval` to verify config changes first.
- Keep `gjallar` (`pubkeys.work`) strictly excluded from personal secrets, tailnet services, and `authorizedKeys`.
