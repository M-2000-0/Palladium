# PALLADIUM — v2.0.0-beta Build Log

**Project**: Palladium — Universal Portable Server Manager  
**Date**: 2026-08-16  
**Status**: All 15 roadmap items (PL-01…PL-15) complete; v2.0.0-beta verified

---

## What was built

### PL-01 — Effortless plug-and-play SSD launch
- **Runtime state** (`palladium/modules/services.sh`) — `record_runtime_state()` persists the list of running services to `data/.runtime-state` (chmod 600) after every `svc_start`/`svc_stop`; `resume_runtime_state()` restarts them on boot.
- **CLI exit-trap fix** (`palladium/palladium`) — previously EVERY exit stopped ALL services (even `palladium status`). Shutdown is now gated behind `PALLADIUM_INTERACTIVE=1`, which is set only when entering the interactive menu. Runtime state is recorded on every exit.
- **`plug-and-play.sh`** — `resume_services()` starts whatever was running the last time the drive was used; adds `--quick` flag and ChromeOS/Crostini detection.

### PL-02 — Single-click launcher for Chromebook/Linux
- **`palladium/install-desktop-entry.sh`** — generates a `palladium.desktop` entry (idempotent) for the app menu, picking the best available terminal (x-terminal-emulator, gnome-terminal, konsole, xfce4-terminal, tilix, lxterminal, alacritty, kitty, wezterm, xterm).
- **`palladium setup-desktop`** — CLI command wiring the installer.
- **`start-palladium.sh`** — rewritten terminal fallback chain (previously only 3 terminals).
- **`chromebook-run.sh`** — Crostini detection + `/mnt/chromeos` mount search + share-with-Linux hint.

### PL-03 — Improved first-run for n8n, PostgreSQL, starter
- **`save_credentials()`** — writes generated DB/user passwords to `$INSTALLED_DIR/<svc>/.credentials` (chmod 600, icacls on Windows).
- **`show_credentials_summary()`** — boxed success card showing instance, URL and credentials after install.
- Wired into the n8n and postgres branches of `wizard_install`.

### PL-04 — Guided starter experience (n8n + PostgreSQL)
- **`starter_guided()`** (`palladium starter`) — explains the stack, confirms, then runs `stack_install starter` and prints "what's next" onboarding.
- **Health checks** — `stack_install` now runs `health_check` after each service starts.

### PL-05 — Status messaging, launch URLs, onboarding feedback
- **`show_launch_urls()`** / **`svc_urls()`** — per-service running-state + `http://host:port` list (prefers LAN IP); new `palladium urls` command; help text updated.

### PL-06 — Premium terminal dashboard
- **`dashboard-tui.sh`** — new Health column via `svc_health()` HTTP probe; new commands `health`, `info <n>` (prints `.meta` + URL), `ps`; header/help updated.

### PL-07 — Robust backup/restore/migration
- **`write_backup_manifest()`** — sidecar `.sha256` manifest (archive, created, version, services, checksum).
- **`backup_verify()`** — gzip integrity + tar readability + sha256-vs-manifest; new `palladium verify` command.
- **`migrate_drive()`** — full export (stops services, tars everything, manifest) with copy-to-new-drive instructions; `palladium migrate`.

### PL-08 — Security by default
- **`set_local_only()`** — rewrites compose `port:port` → `127.0.0.1:port:port` and recreates the container (`palladium security local-only <svc>`).
- **`security_harden()`** (`palladium harden`) — default-password scan, secret-file perms (600), network-exposure scan with one-command local-only binding. New menu option 10; audit-logged.

### PL-09 — App templates/presets
- **New `.stack` files** — `automation` (n8n+PG+Redis), `local-ai` (Ollama + Open WebUI), `web` (nginx+PG+Redis), `data` (PG+Redis+Adminer).
- **`stack_install_tool()`** — non-interactive marketplace `.tool` install so stacks can include marketplace apps.

### PL-10 — Chromebook/Linux first-class compatibility
- Crostini detection (`CROS_SDK_VERSION`, `/mnt/chromeos`, `/opt/google/cros-containers`, `/proc/version`) in `plug-and-play.sh` and `chromebook-run.sh`.

### PL-11 — Optional secure remote access + reverse proxy
- **`remote_tunnel()`** (`palladium remote tunnel`) — SSH reverse tunnel `-R remote:localhost:local` with keepalive.
- **`remote_expose()`** (`palladium remote expose`) — generates a Caddyfile proxying every installed service to `*.domain`; new menu options 6/7.

### PL-12 — Monitoring/alerts/health
- **`http_health()`**, **`monitor_health_check()`** (`palladium monitor health`), **`monitor_watch()`** (`palladium monitor watch <svc>`) — 10s polling, `send_notification` alert on first failure, recovery guidance; alerts logged. New menu options 5/6.

### PL-13 — Marketplace expansion
- **16 new `.tool` files** — Nextcloud, Vaultwarden, Jellyfin, Immich, Paperless-ngx, Home Assistant, WordPress, Ghost, Metabase, NocoDB, Appsmith, Gotify, Ntfy, WireGuard Easy, FileBrowser, Syncthing.

### PL-14 — Clone/migration workflow polish
- **`clone_preflight()`** — verifies target exists, is writable, and has enough space (hard abort).
- **`CLONE_EXCLUDES`** — runtime/transient data (backups, monitor logs, api pid/log, nodes.conf, `.runtime-state`, caddy, `.git`, logs) excluded from clone and full-backup.

### PL-15 — v2.0 beta release (reliability, docs, polish, DX)
- **Version** — `VERSION` → `2.0.0-beta`; `palladium --version` → `v2.0.0-beta`.
- **CHANGELOG.md** — new `[2.0.0-beta]` entry covering all PL items.
- **README.md** — version badge, new commands, expanded feature list.
- **Tests** — unit suite expanded 32 → 54 assertions covering PL-01/04/05/07/08/11/12/14 functions.
- **`.gitattributes`** — enforces LF for `*.sh`/`*.py`/`*.tool`/`*.stack`/`*.yml` (CRLF for `*.ps1`).
- **Test-suite fixes** — brace-balance check now strips single-quoted strings only at token boundaries (fixes false positives from apostrophes and Python f-strings/heredocs); module-sourcing regex `\w+` → `[\w-]+` so `dashboard-tui.sh` is recognized.

### Verification
```
tests/run.sh  →  Phase 1 structural: 208 passed, 0 failed
                 Phase 2 unit:        54 passed, 0 failed
                 Phase 3 integrity:   ALL TESTS PASSED
bash palladium/palladium --version → Palladium v2.0.0-beta
bash -n on every edited script     → clean
```

---

## KEY ARCHITECTURAL DECISIONS

| Decision | Rationale |
|----------|-----------|
| **Runtime state file over DB** | `data/.runtime-state` (plain list, chmod 600) is cheap, greppable, portable, and needs no daemon — matches the plug-and-play philosophy |
| **Interactive-only shutdown** | Subcommands like `status`/`urls` previously stopped every service because the EXIT trap ran unconditionally; gating on `PALLADIUM_INTERACTIVE=1` fixes a silent data-loss footgun |
| **Credentials as per-service `.credentials` file** | Simpler than the encrypted vault for first-run UX; chmod 600 + icacls, and it ships the reminder "credentials saved here" |
| **`127.0.0.1` compose rewrite for local-only** | Re-binding via `sed` on `port:port` keeps compose files portable and requires no firewall changes; recreating the container applies it immediately |
| **Manifest + sha256 sidecar per backup** | `backup_verify` can check gzip structure, tar readability, and checksum independently — migration integrity is testable |
| **`stack_install_tool` non-interactive path** | Stacks should not prompt; marketplace `.tool` metadata (image/port/vars) is enough to compose deterministically |
| **HTTP health probe instead of docker-only** | Container "running" ≠ healthy; a 3s curl to the published port reflects real usability (used in dashboard + monitor) |
| **LF normalization + `.gitattributes`** | The whole repo shipped as CRLF and the bash test suite silently failed; forcing LF for scripts restores CI parity (note: existing committed blobs still contain CRLF — renormalize on next commit) |
| **SSH -R tunnel + generated Caddyfile** | Zero-infrastructure remote access; Caddy gives automatic HTTPS on the public side while Palladium stays LAN-only by default |

---

## ROADMAP STATUS

### 12-Month Roadmap — Month 1–12
- [x] PL-01 — Month 1: effortless plug-and-play SSD launch
- [x] PL-02 — Month 1: single-click launcher for Chromebook/Linux
- [x] PL-03 — Month 1: improved first-run for n8n, PostgreSQL, starter stacks
- [x] PL-04 — Month 2: premium guided starter experience (n8n + PostgreSQL seamless)
- [x] PL-05 — Month 2: status messaging, launch URLs, onboarding feedback
- [x] PL-06 — Month 3: premium terminal dashboard (state, health, ports, quick actions)
- [x] PL-07 — Month 4: robust backup/restore/migration
- [x] PL-08 — Month 5: security by default (local-only defaults, secret handling, access controls)
- [x] PL-09 — Month 6: app templates/presets (automation, local AI, web, data)
- [x] PL-10 — Month 7: Chromebook/Linux first-class compatibility
- [x] PL-11 — Month 8: optional secure remote access + reverse proxy
- [x] PL-12 — Month 9: monitoring/alerts/health
- [x] PL-13 — Month 10: marketplace expansion
- [x] PL-14 — Month 11: clone/migration workflow polish
- [x] PL-15 — Month 12: v2.0 beta release (reliability, docs, polish, DX)

### Post-v2.0 candidates (not started)
| Area | Status | Notes |
|------|--------|-------|
| Plug-and-play GUI | ⏳ | Optional tray app / web landing page on first mount |
| Local-only by default on install | ⏳ | Make `127.0.0.1` binding the default in `wizard_install` |
| Encrypted credential vault UX | ⏳ | Wire vault read into wizard defaults |
| Remote-agent mesh | 🔄 | `remote_nodes_menu` exists; no agent auto-provisioning on the fly |
| zpm package manager | ⏳ | Catalog + manifest + rollback for marketplace tools |

---

## FILE INVENTORY

```
Palladium/
├── VERSION                       # 1.2.0 → 2.0.0-beta
├── CHANGELOG.md                  # new [2.0.0-beta] section
├── README.md                     # badge, commands, features updated
├── AGENT_TODO.md                 # all 15 items [x] with notes
├── PALLADIUM-BUILDLOG.md         # this file
├── .gitattributes                # LF for scripts, CRLF for ps1
│
├── plug-and-play.sh              # resume_services(), Crostini detection, --quick
├── chromebook-run.sh             # /mnt/chromeos search, Crostini detection
├── start-palladium.sh            # 10-terminal fallback chain
│
├── palladium/
│   ├── palladium                 # dispatch: urls/starter/verify/migrate/harden/monitor/remote/security
│   │                             # interactive-only EXIT trap; record_runtime_state on exit
│   ├── install-desktop-entry.sh  # NEW .desktop launcher generator
│   ├── modules/
│   │   ├── services.sh           # record/resume_runtime_state, show_launch_urls, svc_urls
│   │   ├── wizard.sh             # save_credentials, show_credentials_summary
│   │   ├── stacks.sh             # starter_guided, stack_install_tool, health checks
│   │   ├── backup.sh             # write_backup_manifest, backup_verify, migrate_drive
│   │   ├── security.sh           # set_local_only, security_harden
│   │   ├── monitor.sh            # http_health, monitor_health_check, monitor_watch
│   │   ├── remote.sh             # remote_tunnel, remote_expose
│   │   ├── clone.sh              # clone_preflight, CLONE_EXCLUDES
│   │   ├── dashboard-tui.sh      # health column, health/info/ps commands
│   │   └── core.sh               # help text
│   ├── stacks/                   # + automation, local-ai, web, data (.stack)
│   └── marketplace/              # + 16 .tool files (nextcloud … syncthing)
│
└── tests/
    ├── run.sh                    # all three phases
    ├── test_syntax.py            # brace-check + module-regex fixes
    └── unit_test.sh              # 32 → 54 assertions
```

---

## WHAT'S NEXT

1. **Renormalize line endings** — run `git add --renormalize .` and commit so the LF `.gitattributes` actually normalizes existing blobs (repo currently shows a large CRLF→LF diff).
2. **Local-only by default** — flip `wizard_install`/`stack_install` to bind `127.0.0.1` unless the user opts into LAN exposure.
3. **Vault integration** — source wizard defaults from the AES-256 secrets vault, not only `.api_keys`.
4. **Remote agent** — auto-provision agents on registered nodes; wire `remote tunnel` to the Caddyfile output.
5. **Desktop app polish** — real `.desktop` icons (not just `utilities-terminal`), and a tray/menu icon for the launcher.
6. **Release pipeline** — tag `v2.0.0-beta`, confirm CI (shellcheck, unit tests, compose validation) is green after the LF renormalization.

---

*This document captures the complete state of the v2.0.0-beta release as of 2026-08-16. All 15 roadmap items are implemented and verified: 208/208 structural tests and 54/54 unit tests pass, and the CLI reports `Palladium v2.0.0-beta`.*