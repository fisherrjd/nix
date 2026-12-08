---
name: ntfy
description: Send a push notification to Jade's self-hosted ntfy server (https://ntfy.jade.rip) using the `ai-notify` CLI. Use when a long-running task finishes, hits a blocker needing human input, or after publishing an artifact URL you want Jade to open on phone/desktop.
---

# ntfy: send push notifications via `ai-notify`

`ai-notify` is installed on `PATH` by `modules/home_configurations/ai.nix` on personal hosts (`eldo`, `airbook`, `neverland`) and is disabled on `gjallar`.

## Usage

```sh
ai-notify "Build finished"
ai-notify --title "Claude (eldo)" --priority high --url "https://artifact.jade.rip/q3-review" "Review ready"
ai-notify --topic alerts --title "Blocked" --priority urgent "Needs approval on DB migration"
```

## Options

| Flag | Default | Notes |
| :--- | :--- | :--- |
| `--topic <name>` | `$AI_NOTIFY_TOPIC` or `~/.config/ntfy/topic` | Target ntfy topic (kept out of git) |
| `--title <text>` | none | Notification title (include harness + host, e.g. `Claude (eldo)`) |
| `--priority <1..5\|min\|low\|default\|high\|urgent>` | `default` | Use `high` or `urgent` only when blocked or on failure |
| `--url <https://...>` | none | Sets `Click:` header so tapping opens the link (great for `artifact` URLs) |

## Setup

Store the default topic in `~/.config/ntfy/topic` (`chmod 600`), and optionally a bearer token in `~/.config/ntfy/token` (`chmod 600`, or `NTFY_TOKEN`).

## Guidelines

- Keep messages concise (1–2 lines).
- When you publish an `artifact` as part of the task, pass its `https://artifact.jade.rip/<id>` URL via `--url`.
- Never include secrets, tokens, or raw credentials in notification bodies or titles.
