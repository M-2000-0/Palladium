# PALLADIUM (root repo) — AGENT TODO

**Models**: Big Pickle (core UX) · Nemotron 3 Ultra (content) · Hy3 (security) · MiMo V2.5 (release) · DeepSeek V4 Flash (monitoring)
**Updated**: 2026-08-16 · **Source**: ROADMAP.md (12-month roadmap)

## INSTRUCTIONS — READ FIRST

You are the product engineer on Palladium — the open-source portable server platform. Work through the roadmap one month at a time, stopping at whatever is realistic this session.

Complete **ALL items below** in order of priority (blockers first). For every item:

1. Read the relevant code/config first — do not guess.
2. Implement the fix or build the feature yourself.
3. Verify: run the project's typecheck/build/tests (if none exist, add the minimal check — e.g. a transpile check or smoke test).
4. Update this file: mark each item `[x]` and note what you did.
5. If an item is a DECISION (merge/archive/positioning), write your recommendation with reasons in the build log instead of shipping code blindly.

Constraints:
- Match the project's existing conventions; do not touch other projects' code.
- Do not delete user data. Archiving > deleting when unsure.
- Never commit secrets, keys, or .env files to git.
- Run the verification steps before finishing; report exact pass/fail counts.

When you finish, produce a complete build log in the EXACT style of `zambrano os/14ag.md` (Title · Date · Status · What was built · KEY ARCHITECTURAL DECISIONS table · ROADMAP STATUS checkboxes · FILE INVENTORY · WHAT'S NEXT) and save it as `PALLADIUM-BUILDLOG.md` inside this folder.

## PENDING ITEMS — 12-MONTH ROADMAP

- [x] [Big Pickle] PL-01 — Month 1: effortless plug-and-play SSD launch.
      Runtime state persisted to `data/.runtime-state` on every start/stop; `plug-and-play.sh` resumes services on replug; main CLI no longer stops all services on every exit (interactive-only shutdown). Verified by new unit tests.
- [x] [Big Pickle] PL-02 — Month 1: single-click launcher for Chromebook/Linux.
      New `palladium/install-desktop-entry.sh` + `palladium setup-desktop` command; expanded terminal fallbacks (kitty/alacritty/tilix/xfce4-terminal/lxterminal/wezterm); chromebook-run.sh now searches `/mnt/chromeos`.
- [x] [Big Pickle] PL-03 — Month 1: improved first-run for n8n, PostgreSQL, starter stacks.
      Generated credentials saved to per-service `.credentials` (chmod 600) and shown in a credentials summary card after install.
- [x] [Big Pickle] PL-04 — Month 2: premium guided starter experience (n8n + PostgreSQL seamless).
      `starter_guided` (`palladium starter`) + per-service health checks in `stack_install`.
- [x] [Laguna S 2.1] PL-05 — Month 2: status messaging, launch URLs, onboarding feedback.
      `show_launch_urls`/`svc_urls` + `palladium urls` command; onboarding hints in starter.
- [x] [Nemotron 3.5 Lightning] PL-06 — Month 3: premium terminal dashboard (state, health, ports, quick actions).
      Health column (HTTP probe), `health`, `info <n>`, `ps` commands in dashboard-tui.
- [x] [Big Pickle] PL-07 — Month 4: robust backup/restore/migration.
      Backup manifest + sha256 checksums, `backup_verify`, `palladium migrate`.
- [x] [Hy3] PL-08 — Month 5: security by default (local-only defaults, secret handling, access controls).
      `security_harden`, `set_local_only` (127.0.0.1 binding), `palladium security local-only`, `palladium harden`; secret files chmod 600.
- [x] [Nemotron 3 Ultra] PL-09 — Month 6: app templates/presets (automation, local AI, web, data).
      New `automation`, `local-ai`, `web`, `data` `.stack` files; stack installer supports marketplace `.tool` entries non-interactively.
- [x] [Big Pickle] PL-10 — Month 7: Chromebook/Linux first-class compatibility.
      Crostini detection + `/mnt/chromeos` mounts in plug-and-play.sh and chromebook-run.sh.
- [x] [Hy3] PL-11 — Month 8: optional secure remote access + reverse proxy.
      `remote_tunnel` (SSH -R) + `remote_expose` (Caddy Caddyfile generator); `palladium remote tunnel|expose`.
- [x] [DeepSeek V4 Flash] PL-12 — Month 9: monitoring/alerts/health.
      `monitor_health_check`, `monitor_watch` (alert + recovery guidance); `palladium monitor health|watch`.
- [x] [Nemotron 3 Ultra] PL-13 — Month 10: marketplace expansion.
      16 new `.tool` files (Nextcloud, Vaultwarden, Jellyfin, Immich, Paperless-ngx, Home Assistant, WordPress, Ghost, Metabase, NocoDB, Appsmith, Gotify, Ntfy, WireGuard Easy, FileBrowser, Syncthing).
- [x] [Big Pickle] PL-14 — Month 11: clone/migration workflow polish.
      `clone_preflight` space checks; runtime data excluded from clone/full-backup (backups, monitor, API state).
- [x] [MiMo V2.5] PL-15 — Month 12: v2.0 beta release (reliability, docs, polish, DX).
      Version bumped to `2.0.0-beta`; CHANGELOG + README updated; unit tests expanded 32 → 54; `.gitattributes` enforces LF; test-suite fixes (brace check, dashboard-tui module regex).

## BUILD LOG

Complete build log (style of `zambrano os/14ag.md`): see `PALLADIUM-BUILDLOG.md` in this folder.

**Verification (final)**: `tests/run.sh` — 208/208 structural tests passed, 54/54 unit tests passed, all phases GREEN; `palladium --version` → `v2.0.0-beta`.
