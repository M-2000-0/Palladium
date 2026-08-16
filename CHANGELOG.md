# Changelog

## [2.0.0-beta] - 2026-08-16

### Added
- **Plug-and-play resume** (PL-01): services now record their runtime state on start/stop and are automatically resumed when the drive is replugged (`record_runtime_state`, `resume_runtime_state` in services.sh; resume flow in plug-and-play.sh). The main CLI no longer stops all services on every exit - only interactive sessions shut down gracefully.
- **One-click desktop launcher** (PL-02): `install-desktop-entry.sh` creates a `.desktop` entry on Linux, plus a `palladium setup-desktop` command; expanded terminal fallbacks (kitty, alacritty, tilix, xfce4-terminal, lxterminal, wezterm).
- **Improved first-run** (PL-03): generated credentials are saved to a per-service `.credentials` file (chmod 600) and shown in a credentials summary card after installing n8n/Postgres.
- **Guided starter experience** (PL-04): `palladium starter` / `starter_guided` walks through n8n + PostgreSQL install; stack installs now run per-service health checks.
- **Status & launch URLs** (PL-05): `show_launch_urls` / `svc_urls`, `palladium urls` command, and onboarding "what's next" hints.
- **Terminal dashboard upgrades** (PL-06): health column (HTTP probe), plus `health`, `info <n>`, and `ps` commands in dashboard-tui.
- **Robust backups** (PL-07): backup manifest + sha256 checksums, `backup_verify`, and `palladium migrate` for full drive migration.
- **Security by default** (PL-08): `security_harden` (default-password scan, secret-file permissions, local-only binding), `set_local_only` (bind a service to 127.0.0.1), `palladium security local-only <svc>`, `palladium harden`.
- **New stacks** (PL-09): `automation`, `local-ai`, `web`, `data` `.stack` files; stack installer can now use marketplace `.tool` entries non-interactively.
- **ChromeOS/Crostini detection** (PL-10): `/mnt/chromeos` mount paths and Crostini detection in plug-and-play.sh and chromebook-run.sh.
- **Secure remote access** (PL-11): `remote_tunnel` (SSH reverse tunnel) and `remote_expose` (Caddy reverse-proxy Caddyfile generator).
- **Monitoring/health** (PL-12): `monitor_health_check`, `monitor_watch` (alert + recovery guidance), `palladium monitor health|watch <svc>`.
- **Marketplace expansion** (PL-13): 16 new tools - Nextcloud, Vaultwarden, Jellyfin, Immich, Paperless-ngx, Home Assistant, WordPress, Ghost, Metabase, NocoDB, Appsmith, Gotify, Ntfy, WireGuard Easy, FileBrowser, Syncthing.
- **Clone polish** (PL-14): `clone_preflight` space checks, runtime-data exclusions (backups, monitor logs, API state) for clone and full-backup.
- **v2.0-beta release polish** (PL-15): version bumped to 2.0.0-beta, expanded unit test suite (54 tests), and `.gitattributes` enforcing LF line endings for scripts.
- **Test fixes**: brace-balance check now ignores single-quoted strings at token boundaries; module-sourcing regex accepts `dashboard-tui.sh`.

### Changed
- Main CLI dispatch: `setup-desktop`, `urls`, `starter`, `verify`, `migrate`, `harden`, `monitor health|watch`, `remote tunnel|expose`, `security local-only|harden`.
- Monitor and security menus extended with new options.

## [1.2.0] - 2026-07-19

### Added
- **Plugin System** — Dynamic plugin loading (`load_plugins`), install/enable/disable/create commands (`plugin_install`, `plugin_enable`, `plugin_disable`, `plugin_list`, `plugin_create`), sample `hello-world` plugin
- **GitHub Actions CI/CD** — shellcheck linting, unit tests, plugin tests, Docker Compose validation, automated releases on tags
- **Marketplace v2** — Tool ratings (`marketplace_rate`), update checks (`marketplace_check_updates`, `marketplace_update_tool`), community submissions (`marketplace_submit`), ratings display (`marketplace_ratings`)
- **AI Toolkit v2** — Ollama Model Manager (`ai_ollama_models`), RAG Pipeline Builder (`ai_rag_builder`), Prompt Template Library (`ai_prompt_library`)
- **Monitoring Stack** — Full observability: Prometheus + Grafana + Loki + Promtail + Alertmanager with 4 pre-built dashboards (System, Containers, Services, Overview), 25+ alert rules
- **Backup/Clone v2** — Incremental rsync (`backup_incremental`), restic encrypted deduplicated backups (`backup_restic`), rclone cloud sync S3/GDrive/Azure (`backup_rclone`), age-encrypted tarballs (`backup_encrypted`), scheduled backups via cron (`backup_schedule`)
- **Security Hardening** — TOTP 2FA (`security_2fa`), audit log viewer (`security_audit_log`), secrets rotation with age/expiration (`security_secrets_rotation`), CIS Docker Benchmark runner (`security_cis_docker_bench`)
- **REST API Server** — Flask-based API on port 8080 with Bearer auth: status, services CRUD, stacks, backup, marketplace, AI models, multi-host proxy
- **Windows Native Packaging** — WiX MSI installer (`.wxs`), Chocolatey package (`chocolateyinstall.ps1`, `.nuspec`), Winget manifest (`.yaml`), WSL2 auto-setup script (`wsl2-setup.ps1`)
- **Documentation Site** — Markdown docs: index, installation, getting started, CLI reference, REST API, marketplace, AI toolkit, monitoring, backup, security, plugins, architecture, contributing

### Changed
- Main entry point now loads `api.sh` module and plugin system
- Security menu reorganized with hardening section (options 6-9)
- Marketplace browse menu adds ratings (r), updates (u), submit (s) shortcuts
- AI menu adds Ollama Models, RAG Builder, Prompt Library options

### Fixed
- API key generation uses secure random bytes
- Plugin loading validates structure before sourcing
- Restore handles encrypted backups correctly
- WSL2 setup enables systemd and Docker integration

## [1.1.0] - 2026-07-19

### Added
- `sed_inplace()` — cross-platform `sed -i` that works on macOS and Linux
- `validate_sql_input()` — SQL injection prevention in Data workspace
- First-run welcome message with quick-start guide
- Plug-and-play detection flow: OS detection, USB/SSD detection, Docker check, first-run setup
- Shared `palladium` Docker network for inter-service communication
- `healthcheck:` directives on all service templates (n8n, PostgreSQL, Redis, Nginx)
- 12 new marketplace tools: Portainer, Grafana, Prometheus, MinIO, Dozzle, Beszel, pgAdmin, InfluxDB, Caddy, RabbitMQ, Gitea, Mosquitto
- Messaging and Storage categories in marketplace
- `.shellcheckrc` for project linting configuration
- AI API keys now optionally stored in encrypted secrets vault
- `updates.sh` checks GitHub releases API for latest version and offers auto-update
- File locking (`with_lock`) wired into `svc_start` for concurrent safety
- `.initialized` marker file for first-run detection

### Changed
- AI mega-menu (`ai_setup_apps`) rewritten from 83 fictional Docker images to 30 real self-hosted apps using data-driven array
- Marketplace expanded from 9 to 22 tools
- Marketplace browse menu now includes 8 categories: AI, Data, Automation, Web, DevOps, Messaging, Storage, All
- Compose templates no longer use deprecated `version: "3.8"` field
- Stack installer generates secure random passwords instead of hardcoded `changeme`
- `cd` commands in service operations now have error handling
- `plug-and-play.sh` rewritten with full OS detection, Docker readiness check, and first-run flow

### Fixed
- Removed duplicate `port_in_use()`/`port_exposed()` definitions from `security.sh` and `network.sh` (consolidated in `safety.sh`)
- `sed -i` macOS incompatibility across all modules
- Hardcoded `changeme` passwords in stack installer
- `production.stack` misleading description (was "Full monitoring stack", now "Production database and cache layer")
- `dev.stack` description improved for clarity

## [1.0.0] - 2026-07-16

### Added
- Cross-platform OS detection (`detect_os`) — auto-detects Windows/Mac/Linux
- `palladium install-tools` — one-command setup of Git, Docker, Python, Node.js, VS Code
- `palladium dashboard` — interactive terminal dashboard (Claude Code-style TUI)
- `palladium --version` / `-v` flag
- `palladium uninstall` command
- `palladium --debug` / `-d` flag with logging
- `uninstall.sh` and `uninstall.ps1` scripts
- `SECURITY.md` for vulnerability reporting
- `packages.sh` module — cross-platform package management
- `dashboard-tui.sh` module — terminal UI dashboard
- `ensure_docker_in_path()` — finds Docker CLI on Windows outside PATH
- `find_windows_exe()` — searches common install paths on Windows

### Changed
- Menu layout: two-column grid (numbered 1-17 + 0 for Exit)
- `install_docker()` — cross-platform: winget (Windows), brew (macOS), multi-PM (Linux)
- `check_docker_available()` — uses `find_docker_cli()` for broader detection
- Banner: full 6-line ASCII logo restored
- `watch-usb.ps1` — closes File Explorer windows, uses `AppActivate` for foreground
- Secrets vault: upgraded from deprecated `-salt` to `-pbkdf2 -iter 100000`
- README: fixed placeholder URLs, added badges, one-liner install

### Fixed
- `detect_usb_drive()` return value causing `set -e` silent exit
- Menu alignment: Unicode char count via `wc -m` instead of `${#var}` (byte count)
- `sudo apt` error on Windows by detecting OS before package installation
