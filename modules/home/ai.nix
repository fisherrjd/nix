# Consolidated AI harness, skill, guardrail, and health-check module.
#
# Segregates personal hosts (`airbook`, `neverland`, `eldo`) from `gjallar`
# (`profile = "work"`), keeping personal artifact tokens and homelab skills
# completely off the work machine.
{ config, lib, pkgs, machine-name, ... }:
let
  cfg = config.my.ai;

  harnessDirs = {
    claude = [ ".claude/skills" ];
    agents = [ ".agents/skills" ];
    # Antigravity enforces a hardcoded protection boundary on ~/.gemini/** that
    # blocks read_file on symlinks inside ~/.gemini/ resolving to /nix/store.
    # Register ~/.agents/skills via ~/.gemini/config/skills.json instead.
    antigravity = [ ".agents/skills" ];
    gemini = [ ".gemini/skills" ];
    cursor = [ ".cursor/skills" ];
  };

  # Personal artifact skill is vendored from the private fisherrjd/artifact repo
  # (skill/artifact/) so this public flake stays self-contained for CI builds.
  sharedSkills = {
    code-review = ../../ai/skills/shared/code-review;
    jade = ../../ai/skills/shared/jade;
    nixup = ../../ai/skills/shared/nixup;
    pog = ../../ai/skills/shared/pog;
  };
  personalSkills = lib.optionalAttrs (cfg.profile == "personal") (
    {
      homelab-ops = ../../ai/skills/personal/homelab-ops;
    }
    // lib.optionalAttrs cfg.artifact.enable {
      artifact = ../../ai/skills/personal/artifact;
    }
  );
  workSkills = lib.optionalAttrs (cfg.profile == "work") { };
  activeSkills = sharedSkills // personalSkills // workSkills // cfg.extraSkills;

  activeDirs = lib.unique (lib.concatMap (h: harnessDirs.${h}) cfg.harnesses);
  allHarnessDirs = lib.unique (
    (lib.concatLists (lib.attrValues harnessDirs))
    ++ [ ".gemini/antigravity-cli/skills" ".gemini/config/skills" ]
  );

  skillLinks = builtins.listToAttrs (
    lib.concatMap
      (dir:
        lib.mapAttrsToList
          (skillName: skillPath: {
            name = "${dir}/${skillName}";
            value = {
              source = skillPath;
              force = true;
            };
          })
          activeSkills
      )
      activeDirs
  );

  managedSkillPaths = lib.concatMap
    (dir: map (skillName: "${dir}/${skillName}") (lib.attrNames activeSkills))
    activeDirs;

  artifactCli = pkgs.writeShellApplication {
    name = "artifact";
    runtimeInputs = [ pkgs.curl pkgs.coreutils pkgs.gnused pkgs.gawk ];
    text = ''
      exec ${pkgs.bash}/bin/sh ${../../ai/skills/personal/artifact/artifact.sh} "$@"
    '';
  };

  aiDoctor = pkgs.pog {
    name = "ai-doctor";
    description = "Verify AI skills, hooks, tools, and work segregation for ${machine-name} (${cfg.profile})";
    strict = true;
    runtimeInputs = [ pkgs.coreutils pkgs.gnugrep pkgs.jq ]
      ++ lib.optional cfg.artifact.enable artifactCli;
    script = ''
      failures=0
      ok() { green "ok    $1"; }
      info() { blue "info  $1"; }
      warn() { yellow "warn  $1" >&2; }
      fail() { red "FAIL  $1" >&2; failures=$((failures + 1)); }

      echo "host: ${machine-name}"
      echo "profile: ${cfg.profile}"
      echo "harnesses: ${lib.concatStringsSep " " cfg.harnesses}"

      # 1. Verify managed skill symlinks resolve
      skill_paths=(
        ${lib.concatMapStringsSep "\n        " lib.escapeShellArg managedSkillPaths}
      )
      missing_skills=0
      for rel in "''${skill_paths[@]}"; do
        if [ ! -e "$HOME/$rel" ]; then
          fail "missing or broken skill link: ~/$rel"
          missing_skills=$((missing_skills + 1))
        fi
      done
      if [ "$missing_skills" -eq 0 ]; then
        ok "all ''${#skill_paths[@]} managed skill links resolve"
      fi
      ${lib.optionalString (builtins.elem "antigravity" cfg.harnesses) ''
      if [ -e "$HOME/.gemini/config/skills.json" ]; then
        ok "$HOME/.gemini/config/skills.json is installed"
      else
        fail "$HOME/.gemini/config/skills.json missing"
      fi
      ''}

      # 2. Verify guardrail hook script (and advise if settings.json hasn't wired it)
      if [ -x "$HOME/.claude/hooks/ai-guard.sh" ]; then
        ok "$HOME/.claude/hooks/ai-guard.sh is installed"
      else
        fail "$HOME/.claude/hooks/ai-guard.sh missing or not executable"
      fi
      if [ -f "$HOME/.claude/settings.json" ]; then
        if grep -q "ai-guard.sh" "$HOME/.claude/settings.json"; then
          ok "$HOME/.claude/settings.json references ai-guard.sh"
        else
          info "$HOME/.claude/settings.json does not reference ai-guard.sh yet (optional hook)"
        fi
      fi

      ${lib.optionalString (cfg.profile == "personal") ''
      # 3. Personal checks: artifact
      ${lib.optionalString cfg.artifact.enable ''
      token_file="$HOME/.config/artifact/token"
      if [ -n "''${ARTIFACT_TOKEN:-}" ]; then
        ok "ARTIFACT_TOKEN env var is set"
      elif [ -s "$token_file" ]; then
        perms="$(stat -c %a "$token_file" 2>/dev/null || stat -f %Lp "$token_file" 2>/dev/null || echo unknown)"
        if [ "$perms" != "600" ] && [ "$perms" != "400" ]; then
          warn "$token_file permissions are $perms (expected 600 or 400)"
        else
          ok "$token_file present (mode $perms)"
        fi
      else
        fail "no artifact token at $token_file or ARTIFACT_TOKEN"
      fi

      if artifact doctor >/dev/null 2>&1; then
        ok "artifact doctor passed (${cfg.artifact.url})"
      else
        fail "artifact doctor failed (${cfg.artifact.url})"
      fi
      ''}
      ''}

      ${lib.optionalString (cfg.profile == "work") ''
      # 3. Work segregation checks: assert zero personal tools, tokens, or skills on gjallar
      if command -v artifact >/dev/null 2>&1; then
        fail "artifact binary must not be present on work profile"
      else
        ok "artifact binary absent"
      fi

      if [ -e "$HOME/.config/artifact/token" ] || [ -n "''${ARTIFACT_TOKEN:-}" ]; then
        fail "personal artifact token present on work host"
      else
        ok "no personal artifact token present"
      fi

      harness_dirs=(
        ${lib.concatMapStringsSep "\n        " lib.escapeShellArg allHarnessDirs}
      )
      personal_leaks=0
      for dir in "''${harness_dirs[@]}"; do
        for skill in artifact homelab-ops; do
          if [ -e "$HOME/$dir/$skill" ] || [ -L "$HOME/$dir/$skill" ]; then
            fail "personal skill leaked into work harness: ~/$dir/$skill"
            personal_leaks=$((personal_leaks + 1))
          fi
        done
      done
      if [ "$personal_leaks" -eq 0 ]; then
        ok "zero personal skills in work harness directories"
      fi
      ''}

      if [ "$failures" -gt 0 ]; then
        die "$failures check(s) failed" 1
      fi
      ok "all checks passed"
    '';
  };
in
{
  options.my.ai = {
    enable = lib.mkEnableOption "consolidated AI harnesses, skills, guardrails, and doctor" // {
      default = true;
    };

    profile = lib.mkOption {
      type = lib.types.enum [ "personal" "work" ];
      default = if machine-name == "gjallar" then "work" else "personal";
      description = "Trust profile separating personal homelab tools from the work machine.";
    };

    harnesses = lib.mkOption {
      type = lib.types.listOf (lib.types.enum (lib.attrNames harnessDirs));
      default = lib.attrNames harnessDirs;
      description = "AI coding harnesses to link managed skills into.";
    };

    artifact = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = cfg.profile == "personal";
        description = "Install the artifact CLI, skill, and config (disabled on work hosts).";
      };

      url = lib.mkOption {
        type = lib.types.str;
        default = "https://artifact.jade.rip";
        description = "Base URL of the artifact service.";
      };

      tokenFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "Optional out-of-store path (e.g. agenix secret) symlinked to ~/.config/artifact/token.";
      };
    };

    extraSkills = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
      description = "Additional skill directories to link into all enabled harnesses.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs = {
      claude-code = lib.mkIf (builtins.elem "claude" cfg.harnesses) {
        enable = true;
        package = pkgs.claude-code-latest;
        enableMcpIntegration = true;
      };

      antigravity-cli = lib.mkIf (builtins.elem "antigravity" cfg.harnesses) {
        enable = true;
        package = pkgs.antigravity-cli-latest;
        enableMcpIntegration = true;
      };
    };

    home.packages = lib.flatten [
      pkgs.jacobi.kimi-code
      pkgs.jacobi.ccusage
      pkgs.jacobi.hermes-agent
      aiDoctor
      (lib.optional cfg.artifact.enable artifactCli)
    ];

    home.file = skillLinks
      // lib.optionalAttrs (builtins.elem "antigravity" cfg.harnesses) {
      ".gemini/config/skills.json" = {
        force = true;
        text = ''
          {
            "entries": [
              {
                "path": "~/.agents/skills"
              }
            ]
          }
        '';
      };
    }
      // lib.optionalAttrs (builtins.elem "antigravity" cfg.harnesses && config.programs.mcp.servers != { }) {
      # Antigravity creates an empty mcp_config.json on first launch; allow HM to replace it.
      ".gemini/config/mcp_config.json".force = true;
    }
      // {
      ".claude/hooks/ai-guard.sh" = {
        executable = true;
        force = true;
        text = ''
          #!/bin/sh
          set -eu
          payload="$(cat)"
          cmd="$(printf '%s' "$payload" | ${pkgs.jq}/bin/jq -r '.tool_input.command // empty' 2>/dev/null || true)"
          fpath="$(printf '%s' "$payload" | ${pkgs.jq}/bin/jq -r '.tool_input.file_path // .tool_input.path // empty' 2>/dev/null || true)"

          case "$fpath" in
            */.ssh/id_*|*/.config/artifact/token)
              echo "ai-guard: blocked access to sensitive credential path: $fpath" >&2
              exit 2
              ;;
          esac

          if [ -n "$cmd" ]; then
            case "$cmd" in
              *".ssh/id_"*|*".config/artifact/token"*)
                echo "ai-guard: blocked command referencing credential path" >&2
                exit 2
                ;;
            esac

            if printf '%s' "$cmd" | ${pkgs.gnugrep}/bin/grep -Eq '(^|[[:space:];|&])rm[[:space:]]+-[[:alnum:]]*r[[:alnum:]]*f[[:alnum:]]*[[:space:]]+/([[:space:];|&]|$)'; then
              echo "ai-guard: blocked destructive root rm -rf" >&2
              exit 2
            fi

            if printf '%s' "$cmd" | ${pkgs.gnugrep}/bin/grep -Eq '(^|[[:space:];|&])git[[:space:]]+push([[:space:]]|$)' &&
               printf '%s' "$cmd" | ${pkgs.gnugrep}/bin/grep -Eq '(^|[[:space:]])(--force|-f)([[:space:]]|$)' &&
               ! printf '%s' "$cmd" | ${pkgs.gnugrep}/bin/grep -Eq '(^|[[:space:]])--force-with-lease([[:space:]]|$)'; then
              echo "ai-guard: blocked force push (use --force-with-lease or run explicitly)" >&2
              exit 2
            fi

            if printf '%s' "$cmd" | ${pkgs.gnugrep}/bin/grep -Eq '(^|[[:space:];|&])kubectl[[:space:]]+delete([[:space:]]|$)'; then
              echo "ai-guard: blocked destructive kubectl delete" >&2
              exit 2
            fi
          fi
        '';
      };
    };

    xdg.configFile = lib.optionalAttrs cfg.artifact.enable (
      {
        "artifact/url".text = "${cfg.artifact.url}\n";
      }
      // lib.optionalAttrs (cfg.artifact.tokenFile != null) {
        "artifact/token" = {
          source = config.lib.file.mkOutOfStoreSymlink cfg.artifact.tokenFile;
          force = true;
        };
      }
    );
  };
}
