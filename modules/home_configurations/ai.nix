# Consolidated AI harness, skill, guardrail, notification, and health-check module.
#
# Segregates personal hosts (`airbook`, `neverland`, `eldo`) from `gjallar`
# (`profile = "work"`), keeping personal artifact tokens, ntfy hooks, and
# homelab skills completely off the work machine.
{ config, lib, pkgs, flake, machine-name, ... }:
let
  cfg = config.my.ai;
  inherit (pkgs.hax) isLinux;
  jacobi = flake.inputs.jacobi.legacyPackages.${pkgs.stdenv.hostPlatform.system};

  harnessDirs = {
    claude = [ ".claude/skills" ];
    agents = [ ".agents/skills" ];
    antigravity = [ ".gemini/antigravity-cli/skills" ".gemini/config/skills" ];
    gemini = [ ".gemini/skills" ];
    opencode = [ ".config/opencode/skills" ];
    cursor = [ ".cursor/skills" ];
  };

  # Personal artifact skill is vendored from the private fisherrjd/artifact repo
  # (skill/artifact/) so this public flake stays self-contained for CI builds.
  sharedSkills = {
    code-review = ../../ai/skills/shared/code-review;
  };
  personalSkills = lib.optionalAttrs (cfg.profile == "personal") (
    {
      ntfy = ../../ai/skills/personal/ntfy;
      homelab-ops = ../../ai/skills/personal/homelab-ops;
    }
    // lib.optionalAttrs cfg.artifact.enable {
      artifact = ../../ai/skills/personal/artifact;
    }
  );
  workSkills = lib.optionalAttrs (cfg.profile == "work") { };
  activeSkills = sharedSkills // personalSkills // workSkills // cfg.extraSkills;

  activeDirs = lib.concatMap (h: harnessDirs.${h}) cfg.harnesses;
  allHarnessDirs = lib.concatLists (lib.attrValues harnessDirs);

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

  aiNotify = pkgs.pog {
    name = "ai-notify";
    description = "Send a push notification via ntfy (${cfg.ntfy.url})";
    strict = true;
    runtimeInputs = [ pkgs.curl pkgs.coreutils pkgs.gnused ];
    flags = [
      {
        name = "topic";
        short = "T";
        envVar = "AI_NOTIFY_TOPIC";
        description = "Target ntfy topic (defaults to ~/.config/ntfy/topic)";
      }
      {
        name = "title";
        short = "t";
        description = "Notification title";
      }
      {
        name = "priority";
        short = "p";
        description = "Priority (min|low|default|high|urgent|1..5)";
        completion = [ "min" "low" "default" "high" "urgent" ];
      }
      {
        name = "url";
        short = "u";
        description = "Click URL (e.g. artifact.jade.rip link)";
      }
    ];
    arguments = [
      {
        name = "message";
        description = "Notification message";
        variadic = true;
      }
    ];
    script = ''
      if [ "$#" -eq 0 ]; then
        die "message is required" 2
      fi

      read_first_line() {
        local line=""
        if [ -r "$1" ]; then
          IFS= read -r line <"$1" || true
          printf '%s' "$line" | tr -d '\r' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'
        fi
      }

      cfg_dir="''${XDG_CONFIG_HOME:-$HOME/.config}/ntfy"
      if [ -z "$topic" ]; then
        topic="$(read_first_line "$cfg_dir/topic")"
      fi
      if [ -z "$topic" ]; then
        die "no ntfy topic: pass --topic, set AI_NOTIFY_TOPIC, or write $cfg_dir/topic" 2
      fi

      token="''${NTFY_TOKEN:-}"
      if [ -z "$token" ]; then
        token="$(read_first_line "$cfg_dir/token")"
      fi

      args=(-fsS --max-time 10)
      [ -n "$title" ] && args+=(-H "Title: $title")
      [ -n "$priority" ] && args+=(-H "Priority: $priority")
      [ -n "$url" ] && args+=(-H "Click: $url")

      auth_cfg=""
      if [ -n "$token" ]; then
        auth_cfg="$(umask 077 && mktemp)"
        escaped="$(printf '%s' "$token" | sed 's/\\/\\\\/g; s/"/\\"/g')"
        printf 'header = "Authorization: Bearer %s"\n' "$escaped" >"$auth_cfg"
        args+=(-K "$auth_cfg")
      fi

      status=0
      curl "''${args[@]}" -d "$*" ${lib.escapeShellArg cfg.ntfy.url}/"$topic" >/dev/null || status=$?
      [ -n "$auth_cfg" ] && rm -f -- "$auth_cfg"
      exit "$status"
    '';
  };

  aiDoctor = pkgs.pog {
    name = "ai-doctor";
    description = "Verify AI skills, hooks, tools, and work segregation for ${machine-name} (${cfg.profile})";
    strict = true;
    runtimeInputs = [ pkgs.coreutils pkgs.curl pkgs.gnugrep pkgs.jq ]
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
      # 3. Personal checks: artifact + ntfy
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
      ${lib.optionalString cfg.ntfy.enable ''
      ntfy_topic_file="$HOME/.config/ntfy/topic"
      if [ -n "''${AI_NOTIFY_TOPIC:-}" ]; then
        ok "AI_NOTIFY_TOPIC env var is set"
      elif [ -s "$ntfy_topic_file" ]; then
        perms="$(stat -c %a "$ntfy_topic_file" 2>/dev/null || stat -f %Lp "$ntfy_topic_file" 2>/dev/null || echo unknown)"
        if [ "$perms" != "600" ] && [ "$perms" != "400" ]; then
          warn "$ntfy_topic_file permissions are $perms (expected 600 or 400)"
        else
          ok "$ntfy_topic_file present (mode $perms)"
        fi
      else
        fail "no ntfy topic at $ntfy_topic_file or AI_NOTIFY_TOPIC"
      fi

      ntfy_token_file="$HOME/.config/ntfy/token"
      if [ -s "$ntfy_token_file" ]; then
        perms="$(stat -c %a "$ntfy_token_file" 2>/dev/null || stat -f %Lp "$ntfy_token_file" 2>/dev/null || echo unknown)"
        if [ "$perms" != "600" ] && [ "$perms" != "400" ]; then
          warn "$ntfy_token_file permissions are $perms (expected 600 or 400)"
        else
          ok "$ntfy_token_file present (mode $perms)"
        fi
      fi

      if curl -fsS --max-time 5 ${lib.escapeShellArg "${cfg.ntfy.url}/v1/health"} >/dev/null; then
        ok "ntfy reachable (${cfg.ntfy.url})"
      else
        fail "ntfy unreachable (${cfg.ntfy.url})"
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

      if command -v ai-notify >/dev/null 2>&1; then
        fail "ai-notify binary must not be present on work profile"
      else
        ok "ai-notify binary absent"
      fi

      if [ -e "$HOME/.config/artifact/token" ] || [ -n "''${ARTIFACT_TOKEN:-}" ]; then
        fail "personal artifact token present on work host"
      else
        ok "no personal artifact token present"
      fi

      if [ -e "$HOME/.config/ntfy/topic" ] || [ -e "$HOME/.config/ntfy/token" ] || [ -n "''${AI_NOTIFY_TOPIC:-}" ] || [ -n "''${NTFY_TOKEN:-}" ]; then
        fail "personal ntfy config present on work host"
      else
        ok "no personal ntfy config present"
      fi

      harness_dirs=(
        ${lib.concatMapStringsSep "\n        " lib.escapeShellArg allHarnessDirs}
      )
      personal_leaks=0
      for dir in "''${harness_dirs[@]}"; do
        for skill in artifact ntfy homelab-ops; do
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

    ntfy = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = cfg.profile == "personal";
        description = "Install ai-notify and notification hook script (disabled on work hosts).";
      };

      url = lib.mkOption {
        type = lib.types.str;
        default = "https://ntfy.jade.rip";
        description = "Base URL of the ntfy server.";
      };

      topicFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "Optional out-of-store path (e.g. agenix secret) symlinked to ~/.config/ntfy/topic.";
      };

      tokenFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "Optional out-of-store path (e.g. agenix secret) symlinked to ~/.config/ntfy/token.";
      };
    };

    extraSkills = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
      description = "Additional skill directories to link into all enabled harnesses.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = lib.flatten [
      pkgs.claude-code-latest
      pkgs.antigravity-cli-latest
      pkgs.claude-agent-acp
      jacobi.kimi-code
      jacobi.ccusage
      pkgs.omp
      pkgs.wisp
      aiDoctor
      (lib.optional (isLinux || cfg.profile == "work") pkgs.pi-coding-agent)
      (lib.optional (cfg.profile == "work") pkgs.opencode)
      (lib.optional cfg.artifact.enable artifactCli)
      (lib.optional cfg.ntfy.enable aiNotify)
    ];

    home.file = skillLinks // {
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
            */.ssh/id_*|*/.config/artifact/token|*/.config/ntfy/*)
              echo "ai-guard: blocked access to sensitive credential path: $fpath" >&2
              exit 2
              ;;
          esac

          if [ -n "$cmd" ]; then
            case "$cmd" in
              *".ssh/id_"*|*".config/artifact/token"*|*".config/ntfy/"*)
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
    } // lib.optionalAttrs cfg.ntfy.enable {
      ".claude/hooks/ai-notify-hook.sh" = {
        executable = true;
        force = true;
        text = ''
          #!/bin/sh
          set -eu
          payload="$(cat)"
          msg="$(printf '%s' "$payload" | ${pkgs.jq}/bin/jq -r '.message // .title // .stop_reason // "Claude Code needs attention"' 2>/dev/null || echo "Claude Code needs attention")"
          exec ${aiNotify}/bin/ai-notify --title ${lib.escapeShellArg "Claude (${machine-name})"} "$msg"
        '';
      };
    };

    xdg.configFile =
      (lib.optionalAttrs cfg.artifact.enable (
        {
          "artifact/url".text = "${cfg.artifact.url}\n";
        }
        // lib.optionalAttrs (cfg.artifact.tokenFile != null) {
          "artifact/token" = {
            source = config.lib.file.mkOutOfStoreSymlink cfg.artifact.tokenFile;
            force = true;
          };
        }
      ))
      // (lib.optionalAttrs cfg.ntfy.enable (
        (lib.optionalAttrs (cfg.ntfy.topicFile != null) {
          "ntfy/topic" = {
            source = config.lib.file.mkOutOfStoreSymlink cfg.ntfy.topicFile;
            force = true;
          };
        })
        // (lib.optionalAttrs (cfg.ntfy.tokenFile != null) {
          "ntfy/token" = {
            source = config.lib.file.mkOutOfStoreSymlink cfg.ntfy.tokenFile;
            force = true;
          };
        })
      ));
  };
}
