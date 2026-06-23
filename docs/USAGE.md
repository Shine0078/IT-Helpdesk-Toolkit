# Usage Guide

This document walks through each script end-to-end. Run every script from the repository root unless noted.

## 1. Bulk AD User Creation

The CSV must have these columns: `FirstName,LastName,UserName,Department,Title,Path` (`Path` is optional and falls back to `DefaultUserPath` in the config).

```powershell
.\src\scripts\New-BulkADUser.ps1 -CsvPath .\examples\bulk-users.csv -DryRun
.\src\scripts\New-BulkADUser.ps1 -CsvPath .\examples\bulk-users.csv -Verbose
```

- A row with a blank `UserName` is skipped with a warning; the import continues.
- A failed row records an ERROR in `reports/toolkit.log` and increments the `Failed` counter, but does **not** abort the import.
- A JSON summary is written to `reports/bulk-ad-user-summary-<timestamp>.json`.

## 2. Password Reset

```powershell
$pw = Read-Host -AsSecureString "New password"
.\src\scripts\Reset-UserPassword.ps1 -Identity jsmith -NewPassword $pw
'jsmith','adoe' | .\src\scripts\Reset-UserPassword.ps1 -NewPassword $pw
```

- `ConfirmImpact='High'` prompts before each reset unless `-Confirm:$false`.
- Every reset (success or failure) is appended to `reports/password-reset-audit-<timestamp>.json`, stamped with the operator's `$env:USERNAME`.

## 3. System Health Check

```powershell
.\src\scripts\Invoke-SystemHealthCheck.ps1
.\src\scripts\Invoke-SystemHealthCheck.ps1 -ComputerName FILESRV01 `
    -Thresholds @{ CpuPct = 75; MemPctFree = 10; DiskPctFree = 10; UptimeDays = 45 } `
    -CriticalServices wuauserv,WinRM
```

- Collects OS/uptime, average CPU, free memory, fixed disks, and the status of critical services.
- Emits a single-line verdict: **PASS**, **WARN** (only uptime exceeded), or **FAIL**.
- Writes `reports/health-<COMPUTERNAME>-<timestamp>.{csv,json,html}`.

## 4. Software Inventory

```powershell
.\src\scripts\Get-SoftwareInventory.ps1 -OutFormat CSV
.\src\scripts\Get-SoftwareInventory.ps1 -ComputerName FILESRV01 -OutFormat All
```

- Scans both 64-bit and 32-bit registry Uninstall keys, skipping entries without a `DisplayName`.
- De-duplicates products duplicated across hives.
- Writes `reports/software-<COMPUTERNAME>-<timestamp>.{csv,json,html}`.

## Configuration

All scripts load `src/config/config.ps1` if present, otherwise the example file (with a loud warning). Keep your real config in the gitignored `config.ps1` and never check in secrets.

## Tests

```powershell
Invoke-Pester .\tests\Toolkit.Tests.ps1 -Output Detailed
```

The suite verifies that every script parses, begins with a header comment, and contains no obvious hardcoded passwords.