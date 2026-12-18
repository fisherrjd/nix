# Hosts

- **Darwin (macOS)** — [nix-darwin manual](https://daiderd.com/nix-darwin/manual/index.html), shared config in [common_darwin.nix](./common_darwin.nix):
  - [`airbook`](./airbook/README.md)
  - [`gjallar`](./gjallar/README.md)
- **NixOS (Linux)** — [NixOS options](https://search.nixos.org/options), shared module in [common_nixos.nix](./common_nixos.nix) & helpers in [common.nix](./common.nix):
  - [`bifrost`](./bifrost/README.md)
  - [`eldo`](./eldo/README.md)
  - [`neverland`](./neverland/README.md)
- **Shared metadata** — [constants.nix](./constants.nix) (`machines`, `pubkeys`, `logins`, `hostkeys`, `hosts`).
