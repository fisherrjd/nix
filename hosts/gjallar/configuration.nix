{ lib, flake, machine-name, pkgs, ... }:
let
  inherit (lib) mkDefault;
  hostname = "gjallar";
  common = import ../common.nix { inherit flake machine-name pkgs username; };
  username = "jadfis";
  configPath = "/Users/${username}/cfg/hosts/${hostname}/configuration.nix";
in
{
  home-manager.users.jadfis = common.jade;

  documentation.enable = false;
  time.timeZone = common.timeZone;

  environment = {
    systemPath = [ "/opt/homebrew/bin" "/opt/homebrew/sbin" ];
    systemPackages = with pkgs; [
      nodejs
      sinch-cli
      splash
    ];
    variables = {
      NIX_HOST = hostname;
      NIXDARWIN_CONFIG = configPath;
    };
    darwinConfig = configPath;
  };
  deployment = {
    targetHost = hostname;
    targetUser = username;
    buildOnTarget = true;
    allowLocalDeployment = true;
    tags = [ "darwin" "work" ];
  };

  networking = {
    hostName = hostname;
    localHostName = hostname;
    computerName = hostname;
  };

  users.users.jadfis = {
    name = username;
    home = "/Users/${username}";
    openssh.authorizedKeys.keys = common.logins.gjallar;
  };
  system = {
    # nix-darwin's uninstaller evaluates a separate default config with docs
    # enabled. Current nixpkgs/nix-darwin pins disagree on nixos-render-docs
    # flags, so building the uninstaller pulls in a broken darwin manual. We do
    # not use the uninstaller from the system profile on gjallar, so skip it.
    tools.darwin-uninstaller.enable = false;
    primaryUser = mkDefault username;
    stateVersion = 4;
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
  ids.gids.nixbld = 350;

  nix = common.nix // {
    nixPath = [
      "nixpkgs=${flake.inputs.nixpkgs}"
      "darwin=${common.nix-darwin}"
      "darwin-config=${configPath}"
    ];
  };
  services = {
    openssh.enable = true;

    # Splash: Qwen3.8 with DFlash2 speculative decoding on Metal, loopback only.
    # Models download on first start into /private/var/lib/splash; logs in its log/.
    # Saluki ships only an F16 vision projector, which Splash rejects: text only.
    # Disabled 2026-10-14: crash-looped under KeepAlive, re-downloading ~17 MB per restart.
    splash.servers.saluki = {
      enable = false;
      model = "ConwayResearch/Underdog-Saluki-27B-1.0:IQ2-mix";
      port = 8000;
      extraFlags = [ "--language-only" "--idle-release" "off" ];
    };

    skribbl = {
      enable = true;
      user = username;
      secretsDir = "/Users/${username}/.config/sinch/meetings";
      vaultPath = "/Users/${username}/vaults/meetings";
      logDir = "/Users/${username}/Library/Logs/sinch-meetings";
    };
  };

  launchd.user.agents = {
    caffeinate = {
      serviceConfig = {
        Label = "jade.caffeinate";
        ProgramArguments = [ "/usr/bin/caffeinate" "-dims" ];
        RunAtLoad = true;
        KeepAlive = true; # Keeps caffeinate running even if it exits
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
