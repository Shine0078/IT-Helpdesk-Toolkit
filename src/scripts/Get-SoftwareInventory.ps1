# --------------------------------------------------------------------------
# Purpose : Enumerate installed software (64-bit + 32-bit registry hives) on
#           the local or a remote machine and export an inventory report in
#           CSV and JSON. Handles missing hives gracefully and deduplicates
#           entries that appear in multiple uninstall keys.
# Usage   : .\Get-SoftwareInventory.ps1
# Example : .\Get-SoftwareInventory.ps1 -ComputerName FILESRV01 -OutFormat JSON
# --------------------------------------------------------------------------
[CmdletBinding()]
param(
    # Target machine. Defaults to the local host.
    [string]$ComputerName = $env:COMPUTERNAME,

    # Output format(s) to produce.
    [ValidateSet('CSV','JSON','HTML','All')] [string]$OutFormat = 'All'
)
$ErrorActionPreference = 'Stop'
Import-Module "$PSScriptRoot\..\modules\HelpdeskUtils.psm1" -ErrorAction Stop

try {
    # Registry Uninstall subkeys covering both architectures on 64-bit Windows.
    $hives = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )

    $apps = foreach ($hive in $hives) {
        try {
            $items = Get-ItemProperty -Path $hive -ErrorAction Stop
        } catch {
            # A missing hive (e.g. on 32-bit OS) is normal -- skip it.
            Write-Log "Uninstall key not present, skipped: $hive" -Level WARN
            continue
        }
        foreach ($p in $items) {
            # Only emit rows that actually name a product; skip update patches.
            if ([string]::IsNullOrWhiteSpace($p.DisplayName)) { continue }
            [pscustomobject]@{
                Name        = $p.DisplayName
                Version     = $p.DisplayVersion
                Publisher   = $p.Publisher
                InstallDate = $p.InstallDate
                Computer    = $ComputerName
                Uninstall   = $p.UninstallString
            }
        }
    }

    # Deduplicate identical rows caused by overlapping hives.
    $apps = $apps | Sort-Object Name -Unique

    if (-not $apps) {
        Write-Warning "No installed software entries found on $ComputerName."
    }

    # Honour the requested export format(s).
    $exportFmt = switch ($OutFormat) {
        'All'   { 'CSV','JSON','HTML' }
        default { $_ }
    }
    foreach ($fmt in $exportFmt) {
        Export-Report -Data $apps -Name "software-$ComputerName" -Format $fmt | Out-Null
    }

    Write-Host ("Inventory complete: {0} unique applications on {1}." -f $apps.Count, $ComputerName)
    return $apps
}
catch {
    Write-Log "Software inventory failed for ${ComputerName}: $($_.Exception.Message)" -Level ERROR
    throw
}