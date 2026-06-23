# PowerShell IT Helpdesk Automation Toolkit

![PowerShell](https://img.shields.io/badge/language-PowerShell-5391FE?logo=powershell&logoColor=white)
![License: MIT](https://img.shields.io/badge/license-MIT-green)
![Platform](https://img.shields.io/badge/platform-Windows-blue)
![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen)

> This project helps **IT helpdesk technicians** do **repetitious Active Directory and system-administration tasks at scale** without **manual one-off console work or error-prone copy-paste**.

A focused collection of PowerShell scripts for the most common helpdesk workflows: bulk Active Directory user creation, password resets, system health checks, and software inventory reporting. Each script is small, self-contained, fully commented, and writes timestamped audit/report artifacts so every action is traceable and reversible.

---

## Features

- **Bulk AD user provisioning** from a CSV — enabled accounts, forced first-logon password change, per-row error isolation.
- **Password reset + force-change** for one or many identities, with an immutable JSON audit trail.
- **System health check** — CPU, memory, disk, uptime, critical services → PASS/WARN/FAIL verdict + CSV/JSON/HTML reports.
- **Installed software inventory** — 64-bit + 32-bit registry hives, de-duplicated, exportable to CSV/JSON/HTML.
- **Shared utilities module** — centralised logging, config loading, and report export so every script behaves consistently.
- **Safe defaults everywhere** — `SupportsShouldProcess`, `-DryRun`, `ConfirmImpact`, and no hardcoded credentials. Production secrets live in a gitignored `config.ps1`.
- **Pester smoke tests** — syntax + header-comment + secret-detection checks for every script.

## Tech Stack

| Area        | Choice                                                        |
|-------------|------------------------------------------------------------|
| Language    | PowerShell 5.1+ / PowerShell 7 (Core)                     |
| AD access   | `ActiveDirectory` PowerShell module (RSAT)                |
| Remoting    | CIM / WinRM for cross-machine checks                          |
| Reporting   | Built-in `Export-Csv`, `ConvertTo-Json`, `ConvertTo-Html`     |
| Testing     | Pester                                                         |

## Repository Layout

```
IT-Helpdesk-Toolkit/
├── src/
│   ├── scripts/
│   │   ├── New-BulkADUser.ps1
│   │   ├── Reset-UserPassword.ps1
│   │   ├── Invoke-SystemHealthCheck.ps1
│   │   └── Get-SoftwareInventory.ps1
│   ├── modules/
│   │   └── HelpdeskUtils.psm1
│   └── config/
│       └── example-config.ps1          # copy → config.ps1 (gitignored)
├── examples/
│   └── bulk-users.csv
├── tests/
│   └── Toolkit.Tests.ps1
├── docs/
│   └── USAGE.md
└── README.md
```

## Installing and Running

### Prerequisites

- Windows 10/11 or Windows Server 2016+ (the `ActiveDirectory` cmdlets are Windows-only).
- PowerShell 5.1 or PowerShell 7.
- RSAT: Active Directory tools (`AltOffice`/Server Manager → add the **RSAT: Active Directory** capability), or:
  ```powershell
  Add-WindowsCapability -Online -Name "Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0"
  ```
- Pester (optional, for tests):
  ```powershell
  Install-Module Pester -Force -SkipPublisherCheck
  ```
- Appropriate AD permissions to create users / reset passwords, and local admin on target machines for inventory & health checks.

### Installation

```bash
git clone https://github.com/YOUR-USER/IT-Helpdesk-Toolkit.git
cd IT-Helpdesk-Toolkit
```

Create your local, gitignored configuration from the example template:

```powershell
Copy-Item .\src\config\example-config.ps1 .\src\config\config.ps1
notepad .\src\config\config.ps1   # edit domain, OU, SMTP, temp password
```

> `config.ps1` is Git-ignored. **Never commit it**, and never store live credentials there — wire the script into a secrets manager in production.

### Run the scripts

```powershell
# 1) Dry-run a bulk AD import against the sample CSV (writes nothing to AD)
.\src\scripts\New-BulkADUser.ps1 -CsvPath .\examples\bulk-users.csv -DryRun

# 2) Provision for real (per-row confirmation due to ConfirmImpact=Medium)
.\src\scripts\New-BulkADUser.ps1 -CsvPath .\examples\bulk-users.csv

# 3) Reset a password interactively — password never echoed in plaintext
$pw = Read-Host -AsSecureString "New password"
.\src\scripts\Reset-UserPassword.ps1 -Identity jsmith -NewPassword $pw

# Bulk reset via pipeline
'jsmith','adoe' | .\src\scripts\Reset-UserPassword.ps1 -NewPassword $pw

# 4) Local system health check (generates CSV + JSON + HTML under reports/)
.\src\scripts\Invoke-SystemHealthCheck.ps1

# Health check a remote host with custom thresholds
.\src\scripts\Invoke-SystemHealthCheck.ps1 -ComputerName FILESRV01 -Thresholds @{ DiskPctFree = 10; CpuPct = 75 }

# 5) Software inventory → CSV + JSON + HTML
.\src\scripts\Get-SoftwareInventory.ps1 -OutFormat All
```

### Run the tests

```powershell
Invoke-Pester .\tests\Toolkit.Tests.ps1 -Output Detailed
```

## Usage Examples / Screenshots

> Replace the placeholders below with captures from your own environment.

| Bulk AD dry-run summary | Health-check verdict | Software inventory |
|---|---|---|
| ![Bulk AD summary](./docs/images/bulk-ad-summary.png) | ![Health verdict](./docs/images/health-verdict.png) | ![Software inventory](./docs/images/software-inventory.png) |

A generated report looks like this (JSON excerpt from a password-reset audit):

```json
[
  { "Identity": "jsmith", "ResetBy": "helpdesk-op", "At": "2026-06-23T14:09:11", "Status": "Success" }
]
```

See [`docs/USAGE.md`](./docs/USAGE.md) for end-to-end walkthroughs of each script.

## Why I Built This

In every helpdesk I've worked in, the same 5–10 tasks eat the day: onboarding batches of new joiners, resetting passwords after lockouts, sanity-checking a server that "feels slow", and producing software lists for audits. Doing each by hand via the ADUC snap-in or one-liner scripts is slow, inconsistent, and leaves no audit trail. This toolkit turns those chores into repeatable, comment-rich, idempotent commands that any junior technician can run safely — and produces the timestamped reports that compliance teams ask for.

## Contributing

1. Fork the repo, create a feature branch.
2. Keep scripts under ~150 lines; push shared logic to `HelpdeskUtils.psm1`.
3. Every file must keep its header comment block and pass `Invoke-Pester ./tests`.
4. Open a PR describing the user-facing change.

## License

Released under the **MIT License** — see [LICENSE](./LICENSE). Use it, fork it, ship helpdesks faster.