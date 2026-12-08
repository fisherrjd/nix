---
name: nixup
description: Set up or update a per-repo Nix dev environment (default.nix + .envrc + .gitignore) using the nixup CLI. Use when a repo needs a dev toolchain (e.g. "go: command not found"), when creating/scaffolding a new project, when asked to add a language to an environment, or when a repo is missing default.nix/.envrc.
---

# nixup — per-repo Nix dev environments

Every repo on this system gets its toolchain from a `default.nix` (instantiated by direnv
via `.envrc`), not from globally installed compilers. `nixup` generates the `default.nix`.
It pins `jpetrucciani/nix` as the pkgs source and prints the file to **stdout**.

## Setting up a repo (new or missing env)

1. **Review the repo code** to determine what the environment needs, then pick the
   matching `--with_<x>` flags (combine as needed):
   `--with_golang`, `--with_rust`, `--with_python`, `--with_uv` (python via uv2nix),
   `--with_poetry`, `--with_node`, `--with_bun`, `--with_ruby`, `--with_java`,
   `--with_dotnet`, `--with_elixir`, `--with_crystal`, `--with_nim`, `--with_ocaml`,
   `--with_php`, `--with_vlang`, `--with_db_pg` (postgres + helper scripts),
   `--with_db_redis`, `--with_terraform`, `--with_pulumi`, `--with_nvidia`.
   Run `nixup --help` if unsure — the flag list grows over time.

2. **Generate** (stdout → file), from the repo root:
   ```bash
   nixup --with_golang > default.nix
   ```

3. **Check `.gitignore`.** nixup creates a baseline `.gitignore` only if none exists; if
   one already exists it leaves it completely untouched. Either way, verify it contains at
   least:
   - `.direnv/`
   - the common ignores for the repo's language(s) (e.g. Go: nothing extra usually; Python:
     `__pycache__/`, `.venv/`; Node: `node_modules/`; plus `result*` for nix builds, `.env`
     for secrets)

   Add anything missing.

4. **Create `.envrc`:**
   ```
   watch_file default.nix
   if declare -F use_jix >/dev/null 2>&1; then
     use jix || use nix
   else
     use nix
   fi
   ```
   (`watch_file` makes direnv re-instantiate when default.nix changes. `use jix || use nix`
   uses `jix`'s fast L2 cache when installed and falls back cleanly to `nix-direnv` on
   error or on machines without `jix`. Repos may `watch_file` additional inputs — e.g.
   `ge-data` watches its schema file.)

5. **Activate + verify:** `direnv allow`, then confirm the toolchain resolves, e.g.
   `direnv exec . go version` (or `jix develop --cache -c 'go version'` /
   `nix-shell --run 'go version'` if direnv isn't hooked into the current shell).

## Updating an existing environment

- **Bump the pin only** (preserves hand-customizations): `nixup -u` (updates
  `./default.nix`'s fetchTarball pin to the latest `jpetrucciani/nix`).
- **Do NOT regenerate** (`nixup --with_x > default.nix`) over a customized `default.nix` —
  generation overwrites the whole file. Repos commonly hand-extend the generated file
  (extra tools, `__pg` script config, etc. — see `ge-data/default.nix` for the shape).
  To add a language to a customized file, edit it in place following its existing
  `tools = with pkgs; { ... }` structure instead.

## Known gaps in generated output

- `--with_golang` gives `go`, `go-tools`, `gopls` but **not `gcc`** — `go build` fails on
  `runtime/cgo` without it. Add `gcc` to the `tools.go` list (ge-data and ge-mcp both do).

## Notes

- `-s/--srcpath <path>` imports pkgs from a local checkout instead of the pinned tarball;
  `-r owner/repo` / `-b branch` change what gets pinned. Defaults are almost always right.
- The generated file exposes `pkgs` from the pin, a `name`, a `tools` set, and an `env`
  (`pkgs.buildEnv`) — customizations go in `tools`.
