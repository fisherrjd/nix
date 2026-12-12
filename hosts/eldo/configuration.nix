{ config, flake, pkgs, lib, machine-name, ... }:
let
  hostname = "eldo";
  username = "jade";
  ts_ip = "100.66.184.28";
  common = import ../common.nix { inherit flake machine-name pkgs username; };
  # Software factory is a private repo, so it is fetched here instead of being a flake input:
  # only evaluating eldo fetches it (over ssh, as whoever runs the build), never `nix flake update`.
  # Bump: set rev to the new fisherrjd/factory main commit.
  factorySrc = builtins.fetchGit {
    url = "ssh://git@github.com/fisherrjd/factory.git";
    ref = "main";
    rev = "de3895f8b521a6b84484e77c726f1d9c1147e6d3";
  };
  # factory's flake outputs, built against this repo's nixpkgs
  factory = (import "${factorySrc}/flake.nix").outputs {
    self = factory;
    inherit (flake.inputs) nixpkgs;
  };
  # Task-routing daemon (github.com/fisherrjd/router), fetched the same way as factory.
  # Bump: set rev to the new fisherrjd/router main commit.
  routerSrc = builtins.fetchGit {
    url = "ssh://git@github.com/fisherrjd/router.git";
    ref = "main";
    rev = "20e3c895500b3dacd41d87ec3ed8ba1fb44593ae";
  };
  modelRouter = (import "${routerSrc}/flake.nix").outputs {
    self = modelRouter;
    inherit (flake.inputs) nixpkgs;
  };
in
{
  imports =
    [
      # Include the results of the hardware scan.
      ./hardware-configuration.nix
      ../../modules/obsidian-autocommit.nix
      ../../modules/monitoring.nix
      factory.nixosModules.default
      modelRouter.nixosModules.default
      { inherit (common) services; }
    ];
  # Bootloader.
  boot = {
    loader.systemd-boot.enable = true;
    loader.efi.canTouchEfiVariables = true;
    kernel.sysctl = {
      "net.ipv4.ip_forward" = 1;
      "net.ipv4.conf.all.forwarding" = 1;
      "net.ipv4.conf.default.forwarding" = 1;
    };
  };
  age = {
    # decrypt with the ssh host key; jade's key is only for editing (agenix -e)
    identityPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    secrets = {
      factory-github-app-key = {
        file = ../../secrets/factory-github-app-key.age;
        owner = "factory-runner";
        mode = "0400";
      };
      cloudflare-ai-token = {
        file = ../../secrets/cloudflare-ai-token.age;
        owner = "model-router";
        mode = "0400";
      };
      # fine-grained PAT, fisherrjd/ops only, Administration RW; read by the runner's root ExecStartPre
      ops-deployer-token = {
        file = ../../secrets/ops-deployer-token.age;
        owner = "root";
        mode = "0400";
      };
      # litellm + openwebui: env files read by podman as root
      litellm = {
        file = ../../secrets/litellm.age;
        mode = "0400";
      };
      openwebui = {
        file = ../../secrets/openwebui.age;
        mode = "0400";
      };
      grafana-secret-key = {
        file = ../../secrets/grafana-secret-key.age;
        owner = "grafana";
        mode = "400";
      };
    };
  };
  networking = {
    hostName = hostname;
    networkmanager.enable = true;
    interfaces.enp24s0.ipv6.addresses = [ ];
    enableIPv6 = false;
    firewall.allowedTCPPorts = [
      25565
      25566
      8069
      2026 # <--- DEV Postgres DB
      5433
      5432 # ge-data Postgres (TimescaleDB) — k3s ingester connects here; pg_hba is the real gate
      8420 # ge-dashboard web UI (orchestrator API stays on 127.0.0.1:8410, proxied by the dashboard)
    ];
  };
  time.timeZone = common.timeZone;
  i18n = { inherit (common) defaultLocale extraLocaleSettings; };
  users.users.jade = {
    isNormalUser = true;
    description = "Jade Fisher";
    extraGroups = [ "networkmanager" "wheel" ];
    openssh.authorizedKeys.keys = common.logins.eldo;
  };
  programs.nix-ld.enable = true;
  programs.ssh = common.programs.ssh;
  environment.systemPackages = with pkgs; [
    vim
    vscode
    nodejs
  ];
  system.stateVersion = "24.05";

  security.sudo = common.security.sudo;
  environment.variables = {
    NIX_HOST = hostname;
  };
  deployment = {
    targetHost = hostname;
    targetUser = username;
    buildOnTarget = true;
    allowLocalDeployment = true;
    tags = [ "nixos" "server" "homelab" ];
  };

  home-manager.users.jade = common.jade;

  inherit (common) nix;
  systemd = {
    targets = {
      sleep.enable = false;
      suspend.enable = false;
      hibernate.enable = false;
      hybrid-sleep.enable = false;
    };

    # Vanilla Tweaks datapacks (MC 26.3), synced into the world on every start.
    # Replaces all zips in datapacks/, so anything dropped in by hand gets removed.
    services.minecraft-server.preStart = ''
      mkdir -p community_server/datapacks
      rm -f community_server/datapacks/*.zip
      # store files are read-only; the world upgrader needs write access to everything
      cp --no-preserve=mode ${./minecraft-datapacks}/*.zip community_server/datapacks/
    '';

    # World backups every 4h into /var/lib/minecraft-backups, newest 3 kept.
    # Same disk as the server: covers griefing/corruption, not disk failure.
    # Restore: stop the server, replace community_server/ with an extracted archive, start.
    services.minecraft-backup =
      let
        mc = config.services.minecraft-server;
      in
      {
        description = "Back up the minecraft world";
        path = [ pkgs.mcrcon pkgs.gnutar pkgs.zstd ];
        serviceConfig = {
          Type = "oneshot";
          User = "minecraft";
          StateDirectory = "minecraft-backups";
          StateDirectoryMode = "0700";
        };
        script = ''
          rcon() { mcrcon -H 127.0.0.1 -P ${toString mc.serverProperties."rcon.port"} -p '${mc.serverProperties."rcon.password"}' "$@"; }
          # flush chunks to disk and hold off saving so the copy is consistent
          rcon save-off "save-all flush"
          trap 'rcon save-on' EXIT
          tar -C ${mc.dataDir} --zstd -cf "$STATE_DIRECTORY/${mc.serverProperties.level-name}-$(date +%Y%m%d-%H%M).tar.zst" ${mc.serverProperties.level-name}
          ls -1t "$STATE_DIRECTORY"/*.tar.zst | tail -n +4 | xargs -r rm --
        '';
      };
    timers.minecraft-backup = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "0/4:00";
        Persistent = true;
      };
    };
  };

  services =
    {
      obsidian-autocommit = {
        enable = true;
        user = username;
        repoPath = "/home/${username}/syncthing/obsidian";
        gitName = hostname;
      };

      # Hybrid task-routing daemon for factory (github.com/fisherrjd/router)
      model-router = {
        enable = true;
        classifierApiKeyFile = config.age.secrets.cloudflare-ai-token.path;
        settings.classifier = {
          mode = "clef";
          account_id = "36c0711fd0c3d4850285f621950077a2";
          model = "@cf/cloudflare/clef";
        };
      };

      # Software factory: sandbox, runner and web app (github.com/fisherrjd/factory)
      factory = {
        enable = true;
        claudePackage = pkgs.claude-code-latest;
        githubAppId = "5358946"; # GitHub App "fisherrjd-factory" (not a secret)
        githubAppKeyFile = config.age.secrets.factory-github-app-key.path;
        # run previews at <run-id>.preview.jade.rip (router on the tailnet, port 3075)
        previews.enable = true;
        # M5: apply fisherrjd/ops main to the cluster from a gated self-hosted runner
        opsDeployer = {
          enable = true;
          tokenFile = config.age.secrets.ops-deployer-token.path;
          # every namespace ops main renders into (osrs-ge: the ge-* services)
          namespaces = [ "default" "osrs-ge" ];
        };
      };

      monitoring = {
        enable = true;
        secretKeyFile = config.age.secrets.grafana-secret-key.path;
      };

      ntfy-sh = {
        enable = true;
        settings = {
          base-url = "https://ntfy.jade.rip";
          upstream-base-url = "https://ntfy.sh";
          listen-http = "0.0.0.0:8081";
          web-push-file = "/var/lib/ntfy-sh/webpush.db";
          web-push-email-address = "fisherrjd@gmail.com";
        };
      };

      syncthing = {
        enable = true;
        user = username;
        dataDir = "/home/${username}/syncthing";
        configDir = "/home/${username}/.config/syncthing";
        openDefaultPorts = true;
        guiAddress = "0.0.0.0:8384";
        settings = {
          devices = {
            "eldo" = {
              id = "WXGANFF-PYFZNOY-JMMYYOK-CIGDYOK-7TIFCIQ-QXGBKUZ-KBFT3BC-IDQA3A6";
              name = "eldo";
            };
            "atlantis" = {
              id = "7ZCBLK3-K37ZMV4-E3RMCJO-57GVJ4R-POJLDTM-TGMF7Y7-J3TLI6V-2734LAA";
              name = "atlantis";
            };
            "airbook" = {
              id = "7LP4WCW-SJFJC4S-KWM3WTR-PNKUNWV-EZ6BZDZ-NSFKBQ7-WQZFE6U-CRYIDA5";
              name = "airbook";
            };
          };
          folders = {
            "obsidian" = {
              path = "/home/${username}/syncthing/obsidian";
              devices = [ "eldo" "atlantis" "airbook" ];
              ignorePatterns = [
                ".git/"
                ".obsidian/"
                "**/.git/**"
                "**/.obsidian/**"
              ];
            };
          };
        };
      };

      k3s = {
        enable = true;
        role = "server";
        extraFlags = "--disable traefik --tls-san '${ts_ip}'";
      };

      minecraft-server = {
        enable = true;
        eula = true;
        # off: it would also open the rcon port; game port 25566 is in networking.firewall
        openFirewall = false;
        declarative = true;
        # keep in sync with Vanilla Tweaks datapack versions in ./minecraft-datapacks
        package = pkgs.minecraftServers.vanilla-26-3;
        whitelist = {
          Cookapphys = "3138c723-4c0a-4de8-9e39-096c93198e01";
          Cheese0448 = "b7230bd7-fbc0-41a8-8b91-bbb02d11c14b";
          o00gareth00o = "91b3c74e-46d7-457a-b0c4-7843413ee08e";
        };
        serverProperties = {
          enable-rcon = true;
          "rcon.password" = "fart";
          "rcon.port" = 25576;
          server-port = 25566;
          white-list = true;
          enforce-whitelist = true;
          motd = "Not Artistic SMP";
          level-name = "community_server";
          level-seed = "dan_is_a_nerd";
          server-name = "NotArtistic";
          gamemode = 0;
          difficulty = 3;
          max-players = 10;
          bind = "0.0.0.0"; # Allow connections from any IP address
          hardcore = false;
        };
      };

      openssh.enable = true;
      postgresql = {
        enable = true;
        # Pin to the major the existing data dir was initdb'd with. VERIFY before
        # rebuild: `cat /var/lib/postgresql/*/PG_VERSION` on eldo. litellm shares
        # this instance, so a major bump (e.g. unstable moving 16 -> 17) would
        # refuse to start on the old data dir.
        # postgres + timescaledb come from a dedicated flake input
        # (flake.nix#nixpkgs-postgresql) so the ge-data extension version
        # (2.27.2) doesn't move when the unstable nixpkgs input bumps.
        package = (import flake.inputs.nixpkgs-postgresql {
          inherit (pkgs) system;
          config = { allowUnfree = true; };
        }).postgresql_16;
        enableTCPIP = true; # listen on TCP so the k3s ingester pod can reach it
        # TimescaleDB: hypertables + compression for the price history. The lib is
        # preloaded here; the per-database `CREATE EXTENSION` runs when the ge-data
        # schema (init/01_schema.sql) is loaded, not from this config.
        #
        # This resolves `ps.timescaledb` against the `package` above (the pinned
        # nixpkgs-postgresql input), so it stays at 2.27.2 — the version ge-data
        # was initdb'd against — even as the rolling nixpkgs input bumps. When
        # 2.27.2 is no longer loadable (e.g. nixpkgs GC's the old bundle), migrate
        # ge-data to the newer timescaledb and move the nixpkgs-postgresql rev.
        extensions = ps: [ ps.timescaledb ];
        settings.shared_preload_libraries = "timescaledb";
        ensureDatabases = [ "litellm" "ge-data" ];
        ensureUsers = [
          {
            name = "ge-data";
            ensureDBOwnership = true; # owns the like-named ge-data database
          }
        ];
        # mkAfter so litellm's default local/peer rules are APPENDED to, not
        # replaced: one pg_hba rule giving the ge-data role scram access to the
        # ge-data db from the k3s pod network only. CONFIRM the CIDR matches your
        # cluster (k3s/flannel default is 10.42.0.0/16). The role password is set
        # once out-of-band (not in this config); its source of truth is the k3s
        # Secret the ingester reads.
        authentication = pkgs.lib.mkAfter ''
          host  ge-data  ge-data          10.42.0.0/16  scram-sha-256
          host  ge-data  ge-mcp           10.42.0.0/16  scram-sha-256
          host  ge-data  ge-orchestrator  10.42.0.0/16  scram-sha-256
        '';
      };
    };

  virtualisation.podman = {
    enable = true;
    dockerCompat = true; # provide docker → podman symlink
  };

  # litellm, openwebui and n8n (podman oci-containers) were removed 2026-11-10:
  # unused, and podman's layer storage was damaged. Their data stays in the
  # podman volumes lite-llm, open-webui and n8n_data; revert this commit to
  # bring them back.
}
