# WindowsStartupAudit

[![test](https://github.com/Rulle560/WindowsStartupAudit/actions/workflows/test.yml/badge.svg)](https://github.com/Rulle560/WindowsStartupAudit/actions/workflows/test.yml)
[![release](https://img.shields.io/github/v/release/Rulle560/WindowsStartupAudit)](https://github.com/Rulle560/WindowsStartupAudit/releases)
[![license](https://img.shields.io/github/license/Rulle560/WindowsStartupAudit)](LICENSE)

A read-only PowerShell tool that inventories common Windows persistence and auto-start locations, applies explainable risk heuristics, and exports portable JSON, CSV, and Markdown reports.

> Early project notice: this repository is new. Findings are review leads, not proof of malicious behavior. Please validate them before changing a system.

## Why this exists

Windows spreads auto-start behavior across multiple subsystems. During troubleshooting or incident response, it is easy to miss an entry or lose the context needed to review it. WindowsStartupAudit creates one normalized, searchable report while leaving the machine unchanged.

The initial release covers:

- Registry `Run` and `RunOnce` values (user, machine, and 32-bit locations)
- Per-user and all-users Startup folders, including shortcut targets
- Scheduled task executable actions
- Automatically started Windows services
- Authenticode status for executable targets
- Explainable flags for missing targets, volatile/user-writable paths, network paths, unquoted service paths, encoded commands, dynamic execution, and remote URLs

## Quick start

Requirements: Windows PowerShell 5.1+ or PowerShell 7+ on Windows.

```powershell
git clone https://github.com/Rulle560/WindowsStartupAudit.git
cd WindowsStartupAudit
powershell -NoProfile -ExecutionPolicy Bypass -File .\wsa.ps1
```

Run a smaller audit and skip signature checks:

```powershell
.\wsa.ps1 -Source RegistryRun,StartupFolder -SkipSignatureCheck
```

Use it as a module:

```powershell
Import-Module .\WindowsStartupAudit.psd1
Invoke-WindowsStartupAudit -OutputDirectory .\report -PassThru
```

Some system-owned tasks and services may require an elevated terminal to enumerate fully. The tool does not request elevation and never disables or deletes entries.

## Output

Each run can produce:

- `windows-startup-audit.json` for automation
- `windows-startup-audit.csv` for sorting and spreadsheet review
- `windows-startup-audit.md` for a human-readable summary

Risk scores prioritize review; they are not malware verdicts. A legitimate updater in AppData, for example, may receive a low score because the directory is user-writable.

## Test

The test suite has no external dependencies:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\WindowsStartupAudit.Tests.ps1
```

## Roadmap

- [ ] WMI permanent event consumers
- [ ] Winlogon and Image File Execution Options inspection
- [ ] Baseline/diff mode for detecting new persistence
- [ ] Allowlist with documented expiration and rationale
- [ ] SARIF export for security tooling
- [ ] PowerShell Gallery packaging

Ideas, false-positive reports, and safe test fixtures are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

The project uses a documented, evidence-based maintenance process. See
[MAINTENANCE.md](MAINTENANCE.md) for response targets, release rules, and the
public signals used to describe project adoption without inflating metrics.

## Security and privacy

Reports can contain usernames, installed software paths, service accounts, and command-line arguments. Review reports before sharing them publicly. See [SECURITY.md](SECURITY.md) for vulnerability reporting.

## License

[MIT](LICENSE)
