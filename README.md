# Palladium

[![Version](https://img.shields.io/badge/version-2.0.0--beta-blue)]()
[![Platform](https://img.shields.io/badge/platform-Windows%20%7C%20macOS%20%7C%20Linux-lightgrey)]()

## Scope & invariant
Palladium is a portable server-manager/CLI project (shell-first) for installing and operating self-hosted services on local/portable environments. Core invariant (repo intent): service lifecycle and tooling commands are exposed through the `palladium` CLI and scripts; actual behavior depends on host OS/shell/Docker availability.

## Assumes / Guarantees / Non-Goals
| | |
|---|---|
| **Assumes** | A supported shell environment (Windows Git Bash / macOS / Linux). Docker for service/container workflows. Internet access for first-time installs/pulls as applicable. |
| **Guarantees** | Repo contains CLI/framework scripts (`palladium/`, `setup.sh`, `start.sh`, `stop.sh`, `install.sh`, `uninstall.sh`), modules/services/stacks/marketplace assets, docs, tests, and packaging/release files. Version file currently contains `2.0.0-beta`. |
| **Non-goals** | Not a guarantee of secure-by-default production hosting. No claim that every listed service/module works on every OS/architecture without environment-specific validation. No formal verification of backup/migration/hardening safety beyond script behavior. |

## Verification & how to reproduce
No CI workflow was reviewed in this pass (repo contains `.github/`; workflow contents not audited here). Test assets exist under `tests/` (6 files/entries counted), but tests were not executed.

Manual/local smoke (not executed in this pass):
```bash
./setup.sh
./start.sh
# or
palladium --version
palladium status
```

Evidence checked: `README.md`, `LICENSE`, `COMMERCIAL-LICENSE`, `VERSION`, `.github/`, `palladium/modules` (31 entries), `palladium/marketplace` (37 entries), `palladium/services` (5 entries), `palladium/stacks` (8 entries), `tests/` (6 entries), scripts (`setup.sh`, `start.sh`, `stop.sh`, `install.sh`, `uninstall.sh`).

## Known failure modes & what still breaks
- README contains internal inconsistencies (e.g., badge/version and directory-layout version text differ; module/marketplace/test counts differ from filesystem counts in this pass).
- Host-dependent behavior (Docker, shell, permissions, filesystem paths, USB autorun) can fail across OSes.
- Security/hardening commands require manual review before use on real systems.
- No executed test/CI evidence in this pass; runtime behavior may regress.

## Status & license
- **Status:** Beta/experimental (version file: `2.0.0-beta`).
- **License:** Dual-license model present: Apache 2.0 (`LICENSE`) + Commercial License (`COMMERCIAL-LICENSE`). Review both files before use/distribution.

## Unverified claims to flag
- README claims “27 core modules / 22 tool catalog / 32 unit tests” conflict with observed counts in this pass (modules 31, marketplace 37, tests dir 6 entries). Actual test case count not executed.
- “Plug-and-play”, “works on any machine”, and security/hardening effectiveness claims are not validated here.
- Version references are inconsistent in README (`2.0.0-beta` badge vs `1.1.0` in layout text); `VERSION` file is `2.0.0-beta`.