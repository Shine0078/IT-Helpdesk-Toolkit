# --------------------------------------------------------------------------
# Purpose : Collect a local machine health snapshot (CPU, memory, disk,
#           uptime, key services) and export CSV + JSON + HTML reports plus a
#           PASS/WARN/FAIL verdict. Designed to be run on-demand by helpdesk
#           staff against the local or a remote host (via -ComputerName).
# Usage   : .\Invoke-SystemHealthCheck.ps1
# Example : .\Invoke-SystemHealthCheck.ps1 -ComputerName FILESRV01 -Thresholds @{ DiskPctFree = 15 }
# --------------------------------------------------------------------------
[CmdletBinding()]
param(
    # Remote machine to inspect. Defaults to the local host.
    [string]$ComputerName = $env:COMPUTERNAME,

    # Tunable thresholds; override defaults per environment as needed.
    [hashtable]$Thresholds = @{
        CpuPct      = 85    # WARN if sustained CPU utilisation exceeds this %
        MemPctFree  = 15    # WARN if free memory drops below this %
        DiskPctFree = 15    # WARN if any fixed disk freespace < this %
        UptimeDays  = 30    # INFO flag if uptime exceeds this many days (reboot reminder)
    },

    # Services whose "Running" state is considered critical for health.
    [string[]]$CriticalServices = @('wuauserv','WinRM','Spooler')
)
$ErrorActionPreference = 'Stop'
Import-Module "$PSScriptRoot\..\modules\HelpdeskUtils.psm1" -ErrorAction Stop

$isLocal = $ComputerName -eq $env:COMPUTERNAME -or $ComputerName -eq 'localhost' -or $ComputerName -eq '.'

try {
    if (-not $isLocal) {
        if ($PSVersionTable.PSEdition -eq 'Core') {
            if (-not (Get-Module -ListAvailable Microsoft.PowerShell.Remoting.WinRM)) {
                Write-Warning "Cross-machine checks may need the WinRM module on PowerShell Core."
            }
        }
        if (-not (Test-WSMan -ComputerName $ComputerName -ErrorAction SilentlyContinue)) {
            throw "WinRM is not reachable on '$ComputerName'. Run 'winrm quickconfig' on the target or use DCOM."
        }
    }

    # --- Operating system / uptime -------------------------------------
    $osCimParams = @{ ClassName = 'Win32_OperatingSystem' }
    if (-not $isLocal) { $osCimParams['ComputerName'] = $ComputerName }
    $os = Get-CimInstance @osCimParams
    $uptimeDays = ((Get-Date) - $os.LastBootUpTime).TotalDays

    # --- CPU --------------------------------------------------------------
    $cpuCimParams = @{ ClassName = 'Win32_Processor' }
    if (-not $isLocal) { $cpuCimParams['ComputerName'] = $ComputerName }
    $cpu = @(Get-CimInstance @cpuCimParams)
    $cpuPct = if ($cpu.Count) { ($cpu.LoadPercentage | Measure-Object -Average).Average } else { 0 }
    if ($null -eq $cpuPct) { $cpuPct = 0 }

    # --- Memory -----------------------------------------------------------
    $totalGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
    $freeGB  = [math]::Round($os.FreePhysicalMemory  / 1MB, 2)
    $memPctFree = if ($totalGB -gt 0) { [math]::Round(($freeGB / $totalGB) * 100, 1) } else { 0 }

    # --- Volumes ----------------------------------------------------------
    $diskCimParams = @{ ClassName = 'Win32_LogicalDisk'; Filter = 'DriveType=3' }
    if (-not $isLocal) { $diskCimParams['ComputerName'] = $ComputerName }
    $disks = Get-CimInstance @diskCimParams |
        ForEach-Object {
            $sizeGB = [math]::Round($_.Size / 1GB, 2)
            $freeGB = [math]::Round($_.FreeSpace / 1GB, 2)
            $pctFree = if ($_.Size -gt 0) { [math]::Round(($_.FreeSpace / $_.Size) * 100, 1) } else { 0 }
            [pscustomobject]@{ Drive=$_.DeviceID; SizeGB=$sizeGB; FreeGB=$freeGB; PctFree=$pctFree }
        }

    # --- Critical services ----------------------------------------------
    $svcStates = foreach ($s in $CriticalServices) {
        $svcParams = @{ Name = $s; ErrorAction = 'SilentlyContinue' }
        if (-not $isLocal) { $svcParams['ComputerName'] = $ComputerName }
        $svc = Get-Service @svcParams
        [pscustomobject]@{ Name=$s; Status=($svc.Status -as [string]); Running=$svc.Running }
    }

    # --- Verdict aggregation --------------------------------------------
    $issues = @()
    if ($cpuPct        -gt $Thresholds.CpuPct)      { $issues += "CPU high ($cpuPct%)" }
    if ($memPctFree    -lt $Thresholds.MemPctFree) { $issues += "Memory low ($memPctFree% free)" }
    foreach ($d in $disks) {
        if ($d.PctFree -lt $Thresholds.DiskPctFree) { $issues += "Disk $($d.Drive) low ($($d.PctFree)% free)" }
    }
    foreach ($svc in $svcStates) {
        if ($svc.Running -ne $true) { $issues += "Service $($svc.Name) not running" }
    }
    if ($uptimeDays -gt $Thresholds.UptimeDays) { $issues += "Uptime high ($([math]::Round($uptimeDays,0)) days)" }

    $verdict = if ($issues.Count -eq 0) { "PASS" }
               elseif ($issues | Where-Object { $_ -match 'low|high|not running' }) { "FAIL" }
               else { "WARN" }

    # --- Assemble + export the report -----------------------------------
    $report = [pscustomobject]@{
        ComputerName = $ComputerName
        CheckedAt    = (Get-Date)
        Verdict      = $verdict
        CpuPct       = [math]::Round($cpuPct,1)
        MemTotalGB   = $totalGB
        MemFreeGB    = $freeGB
        MemPctFree   = $memPctFree
        UptimeDays   = [math]::Round($uptimeDays,0)
        Issues       = ($issues -join "; ")
    }

    Export-Report -Data $report -Name "health-$ComputerName" -Format CSV
    Export-Report -Data $report -Name "health-$ComputerName" -Format HTML
    $json = Export-Report -Data $report -Name "health-$ComputerName" -Format JSON

    Write-Host "Health verdict for ${ComputerName}: $verdict"
    if ($issues) { Write-Host ("Issues: " + ($issues -join "`n- ")) }
    Write-Host "Report: $json"
}
catch {
    Write-Log "Health check failed for ${ComputerName}: $($_.Exception.Message)" -Level ERROR
    throw
}