{ flake, lib, pkgs, ... }:
let
  hostname = "gjallar";
  username = "jadfis";
  switchboard = import ../../modules/switchboard.nix { inherit (flake.inputs) nixpkgs; };
in
{
  imports = [
    switchboard.darwinModules.default
  ];

  environment = {
    systemPath = [ "/opt/homebrew/bin" "/opt/homebrew/sbin" ];
    systemPackages = with pkgs; [
      nodejs
      omlx
      sinch-cli
    ];
  };

  networking = {
    hostName = hostname;
    localHostName = hostname;
    computerName = hostname;
  };

  system = {
    # nix-darwin's uninstaller evaluates a separate default config with docs
    # enabled. Current nixpkgs/nix-darwin pins disagree on nixos-render-docs
    # flags, so building the uninstaller pulls in a broken darwin manual. We do
    # not use the uninstaller from the system profile on gjallar, so skip it.
    tools.darwin-uninstaller.enable = false;
    # Wake the Mac at 6:58 daily (works with the lid closed, on AC power) so the
    # 7:00 todo-digest and 7:15 gitlab-issue-agent launchd jobs below actually
    # fire. caffeinate cannot
    # prevent lid-close sleep, and launchd skips a missed StartCalendarInterval if
    # the machine was off. pmset stores one repeating wake event system-wide and
    # re-running the command is idempotent, so an activation script is the
    # declarative-enough home for it (nix-darwin has no native pmset repeat option).
    activationScripts.postActivation.text = ''
      echo "setting daily 06:58 wake for todo-digest and gitlab-issue-agent" >&2
      pmset repeat wake MTWRFSU 06:58:00
    '';
  };

  services.skribbl = {
    enable = true;
    user = username;
    secretsDir = "/Users/${username}/.config/sinch/meetings";
    vaultPath = "/Users/${username}/vaults/meetings";
    logDir = "/Users/${username}/Library/Logs/sinch-meetings";
  };

  # Switchboard harness with containerized sandboxes (github.com/fisherrjd/switchboard-tek)
  # Uses the existing Docker runtime on gjallar (OrbStack / Docker Desktop / Rancher / Homebrew).
  services.switchboard = {
    enable = true;
    user = username;
    home = "/Users/${username}/switchboard";
    runtime = "docker";
    host = "127.0.0.1";
    port = 9999;
    vm.manage = false;
    egressProxy = {
      enable = true;
      registries = [
        {
          host = "gitlab.com";
          pathPatterns = [
            "/api/v4/packages/npm/*"
            "/api/v4/groups/*/-/packages/npm/*"
            "/api/v4/projects/*/packages/npm/*"
          ];
          npmrcFile = "/Users/${username}/.npmrc";
        }
      ];
    };
  };

  launchd.user.agents = {
    # oMLX: MLX inference server (OpenAI and Anthropic compatible), loopback only.
    # Runs as me so it serves models from ~/.cache/huggingface/hub and keeps its
    # state in ~/.omlx. Per-model settings (MTP, trust remote code, SSD n-gram
    # offload) live in ~/.omlx/model_settings.json, which oMLX rewrites itself.
    # Models load on first request, so an idle server holds no model memory.
    # Admin page: http://127.0.0.1:8010/admin
    omlx = {
      serviceConfig = {
        Label = "jade.omlx";
        ProgramArguments = [
          "${pkgs.omlx}/bin/omlx"
          "serve"
          "--host"
          "127.0.0.1"
          "--port"
          "8010"
        ];
        RunAtLoad = true;
        KeepAlive = true;
        ProcessType = "Interactive"; # keep inference off the efficiency cores
        StandardOutPath = "/Users/${username}/Library/Logs/omlx.log";
        StandardErrorPath = "/Users/${username}/Library/Logs/omlx.log";
      };
    };

    # Daily GitLab status to Slack: `triage functions --slack` runs the full cycle
    # (triage to files -> KB digest folding the verdicts in -> ONE Slack post).
    # LM Studio server is started best-effort first; if it or the model is
    # unavailable, triage records errors and the digest falls back to facts-only,
    # so the post still goes out.
    gitlab-issue-agent = {
      serviceConfig = {
        Label = "com.sinch.gitlab-issue-agent";
        ProgramArguments = [
          "/bin/sh"
          "-c"
          (lib.concatStringsSep "; " [
            "/Users/${username}/.lmstudio/bin/lms server start || true"
            # Hard wall-clock cap. launchd will NOT start a run while the previous
            # instance is still alive, so one hung run silently kills the schedule
            # until someone notices: on 2026-09-05 a GitLab read with no timeout
            # hung and no daily cycle ran for six days. A normal run is ~10 min;
            # 2h is generous and still leaves 22h of slack before the next fire.
            "${pkgs.coreutils}/bin/timeout -k 30 7200 /Users/${username}/.nix-profile/bin/direnv exec . triage functions --slack"
          ])
        ];
        WorkingDirectory = "/Users/${username}/github/gitlab-issue-agent";
        StartCalendarInterval = [{ Hour = 7; Minute = 15; }];
        RunAtLoad = false; # no catch-up burst after wake
        StandardOutPath = "/Users/${username}/github/gitlab-issue-agent/out/agent.log";
        StandardErrorPath = "/Users/${username}/github/gitlab-issue-agent/out/agent.log";
      };
    };

    # Daily personal TODO digest, weekdays 07:00. The script lives in the `todo`
    # skill (jade-claude-team repo, linked at ~/.claude/skills/todo): a headless
    # `claude -p "/todo digest"` builds ~/.claude/triage/<date>.md, then the
    # functions_updates bot DMs the Top 5 and a dialog offers to open the /todo
    # chat. The script caps the Claude run at 25 min and the dialog at 4h, so a
    # stuck run cannot block the next day's fire.
    todo-digest = {
      serviceConfig = {
        Label = "com.jade.todo-digest";
        ProgramArguments = [
          "/bin/sh"
          "/Users/${username}/.claude/skills/todo/scripts/daily-digest.sh"
        ];
        WorkingDirectory = "/Users/${username}";
        StartCalendarInterval =
          map (day: { Weekday = day; Hour = 7; Minute = 0; }) [ 1 2 3 4 5 ];
        RunAtLoad = false; # no catch-up burst after wake
        StandardOutPath = "/Users/${username}/.claude/triage/logs/launchd.log";
        StandardErrorPath = "/Users/${username}/.claude/triage/logs/launchd.log";
      };
    };
  };

  homebrew = {
    enable = true;
    taps = [
    ];
    brews = [
      "claude-squad"
    ];
    casks = [
      "font-caskaydia-cove-nerd-font"
    ];
  };
}
