---
name: pog
description: Build CLI tools declaratively in Nix with jpetrucciani/pog - flags, subcommands, generated help, shell completions, and shellcheck in the build. Use when writing or editing a pog script, packaging a bash tool in ~/cfg/packages, or when asked to "make it a pog script". Auto-triggers on - "pog", "pog.pog", "pogFn", "carapace spec", "pog completions", "declarative CLI in nix".
---

# pog

A Nix library that turns a declaration into a checked bash CLI: flag parsing, help text,
recursive subcommands, and shell completions for 11 shells. Generated output is a single
unwrapped bash file, formatted with `shfmt` and linted with `shellcheck` at build time.

Upstream: `github:jpetrucciani/pog`. Local docs live in the repo under `docs/`.

## Availability in ~/cfg

`pkgs.pog` is already exposed, via the jacobi overlay in `~/cfg/default.nix`:

```nix
(_: prev: { inherit (prev.jacobi) ... pog; })
```

So `callPackage ./thing.nix { }` resolves a `pog` argument with no flake change. pog arrives
transitively as `jacobi` -> `hex` -> `pog`, so its version tracks the jacobi input.

**Call it as `pog { ... }`, not `pog.pog { ... }`.** The attrset is a functor; `pog.pog` does
not exist and fails with `attribute 'pog' missing`. The `pog.completions`, `pog.parsing` and
`pog.helpers` attributes are reached off the same value.

## Minimal shape

```nix
{ lib, pog, coreutils, jq }:
pog {
  name = "mytool";
  version = "0.1.0";
  description = "one line, shown in help";
  runtimeInputs = [ coreutils jq ];
  flags = [ ];
  arguments = [ ];
  script = ''echo hi'';
}
```

## Non-obvious behaviours

These are the ones that cost time. Read them before writing the declaration.

### 1. A parent with subcommands dies on an unknown first positional

`pog/default.nix` dispatch emits `*) die "unknown command: '$1'" 3`. There is no fallthrough,
so a bare-positional UX (`mytool some-item`) cannot be expressed once `commands` is non-empty.
Make it an explicit subcommand (`mytool open some-item`). `default = true` on one subcommand
only covers the *no-argument* case.

### 2. pog does not set `set -euo pipefail`

The generated preamble sets traps and colors but no shell options. If the script relies on
`set -e` semantics, state it yourself at the top of the script string.

### 3. `meta` and `longDescription` are not accepted arguments

`pogFn` throws on unexpected arguments. Add meta afterwards:

```nix
(pog { ... }).overrideAttrs (_: {
  meta = { mainProgram = "mytool"; license = lib.licenses.mit; };
})
```

### 4. There is no built-in `--version`

`version` sets the derivation version only. If runtime version reporting matters (diagnosing a
stale activation, for instance), add a `version` subcommand that prints an interpolated string.
`--version` as a flag is not available.

### 5. Keep long bodies in a real `.sh` file

`script` is a plain string, so `builtins.readFile ./lib.sh` works and is strongly preferred for
anything past ~30 lines. It keeps shellcheck, shfmt and editor tooling working on the source,
and it means dense `awk`/`jq`/`printf` blocks need no Nix escaping (`${` would otherwise become
`''${` everywhere). Verified against a 300-line body with nested awk, `${var##*/}` expansions
and literal tabs: byte-identical in the output.

Inject Nix-side values with a small prelude rather than escaping the whole body:

```nix
prelude = ''
  set -euo pipefail
  WS="''${MYTOOL_ROOT:-${somePath}}"
'';
library = builtins.readFile ./lib.sh;
cmd = body: prelude + library + "\n" + body + "\n";
```

Each subcommand's `script` then becomes `cmd ''do_the_thing "$1"''`. Note this duplicates the
library once per subcommand in the generated file: correct, but a 300-line library across 9
commands produces a ~3500-line artifact. Fine for generated output, surprising if unexpected.

### 6. Shellcheck failures fail the build

This is the point, but it will reject working scripts on first port. Two that come up:

- **SC2016** on single-quoted `printf` formats containing backticks (markdown output). It is a
  false positive there; `# shellcheck disable=SC2016` above the function is the fix.
- **SC2015** on `a && b || c`. Rewrite as `if a; then b; else c; fi`.

### 7. `$0` is the real path, because there is no wrapper

The installPhase writes `#!/bin/bash` and cats the body into `$out/bin/<name>`: no makeWrapper,
no `.<name>-wrapped`. So a script that re-invokes itself (fzf `--preview`, `--bind`) can use `$0`.
Normalise it, since `$0` is relative when invoked as `./tool`:

```bash
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
```

## Declaration reference

### Flags

```nix
flags = [{
  name = "config";        # long name; --config
  short = "c";            # defaults to the first letter of name; "" to disable
  description = "...";
  argument = "FILE";      # placeholder shown in help
  default = "/etc/x";
  envVar = "CONFIG_PATH"; # defaults to POG_<NAME>
  required = true;        # omission triggers an interactive prompt
  bool = true;            # no value
  optionalValue = true;   # --color or --color=blue; mutually exclusive with bool
  repeatable = true;      # value flag -> bash array; bool flag -> count
  hidden = true;          # invocable, omitted from help and completion
  persistent = true;      # inherited by descendant commands
  completion = [ "a" "b" ];
}];
exclusiveFlags = [ [ "json" "yaml" ] ];   # using both exits 2
```

The flag's value lands in a bash variable named after `name`, with `-` replaced by `_`.

### Arguments

```nix
arguments = [ "INPUT" "OUTPUT" ];                       # compact form
arguments = [{ name = "kind"; description = "..."; completion = ...; variadic = true; }];
```

Only the last argument may be `variadic`. Values stay in `$@`; the names drive help and
completion only. Default `argumentCompletion` is `"files"`.

### Commands

```nix
commands = [{
  name = "deploy";
  aliases = [ "ship" ];
  group = "operations";     # groups the help listing
  default = true;           # runs when the parent is invoked bare; at most one
  hidden = true;
  description = "...";
  flags = [ ]; arguments = [ ]; commands = [ ];   # recursive
  script = ''...'';
}];
```

Setting both a parent `script` and a `default = true` child is an eval-time error.

### Parsing modes

`parsing = pog.parsing.<mode>`. Default: parents non-interspersed, leaves interspersed.

| Mode | Unknown flags | Stops at first positional |
| --- | --- | --- |
| `interspersed` | error | no |
| `nonInterspersed` | error before first positional | yes |
| `passthrough` | preserved in `$@` | no |
| `disabled` | never consumed, all preserved | n/a |

`passthrough` is leaf-only (a parent forwarding unknown tokens while also choosing a subcommand
is ambiguous) and is the mode for wrapping another CLI.

### Completions

`pog.completions.<constructor>`:

`values` `files` `directories` `executables` `dynamic` `merge` `list` `uniqueList` `multipart`
`prefix` `suffix` `noSpace` `filterUsed` `withUsage` `message` `delegate` `rawCarapace`

Dynamic providers run at completion time, one candidate per line:

```nix
completion = pog.completions.dynamic {
  runtimeInputs = [ coreutils findutils ];   # the provider has its OWN PATH
  script = ''find "$root" -maxdepth 2 -type d | sort -u'';
};
```

Provider `runtimeInputs` are separate from the command's, so declare everything the provider uses.
Tab-separated output gives `value<TAB>description<TAB>style`. Anything on stdout becomes a
candidate, so keep diagnostics off stdout and fail quietly.

Build output includes `share/carapace/specs/<name>.yaml`, a `_<name>_complete` binary, and
adapters under `share/pog/completions/{bash,zsh,fish,nushell,powershell,...}`.

### Other arguments

`hostCommands`, `bashBible` (injects bash-bible helpers), `beforeExit`, `strict`, `flagPadding`,
`showDefaultFlags`, `shortDefaultFlags`, `persistentFlags`, `parsedFlags`.

`pog.helpers` provides small predicate builders (`var.notEmpty`, `file.exists`, `dir.empty`,
`timer.start`) and `pog._` holds absolute store paths to common binaries (`pog._.jq`,
`pog._.awk`, `pog._.sed`). Using `pog._.*` is stronger than PATH pinning where GNU-vs-BSD
differences matter.

### Portable outputs

`pog.toArx`, `pog.toAppImage`, `pog.toHostScript` bundle the closure or degrade to a bash-only
script for machines without Nix. Only relevant when distributing off-machine.

## Worked examples in ~/cfg

- `mods/pog/refresh.nix`: a pog builder used as an overlay (`final.pog`), with value flags,
  `envVar` defaults and a long script body. It generates the nightly package refresh scripts.
- `mods/pog/colmena.nix`: another overlay-level pog wrapper.
- `modules/home_configurations/ai.nix` (`aiDoctor`): a small `strict = true` pog script built
  inside a home-manager module, using pog's `green` / `red` / `die` helpers.
