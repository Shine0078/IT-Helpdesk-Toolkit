# --------------------------------------------------------------------------
# Purpose: Shared helper functions reused across all IT Helpdesk Toolkit
#          scripts (logging, path/cfg loading, report export). Importing
#          this module keeps each script focused on its business logic.
# Usage:   Import-Module "$PSScriptRoot\..\modules\HelpdeskUtils.psm1"
# --------------------------------------------------------------------------

# Ensure a target directory exists, creating it on demand. Safe to call when
# the path already exists.
function Ensure-Directory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$Path
    )
    if (-not (Test-Path -Path $Path)) {
        New-Item -ItemType Directory -Path $Path -Force | Out-Null
    }
}

# Resolve and dot-source the runtime config. Falls back to the example file
# so scripts remain runnable in a fresh checkout; warns loudly if the real
# config is missing so operators don't accidentally use placeholder values.
function Import-ToolConfig {
    [CmdletBinding()]
    param(
        [string]$ConfigDir = "$PSScriptRoot\..\config"
    )
    $real      = Join-Path $ConfigDir "config.ps1"
    $example   = Join-Path $ConfigDir "example-config.ps1"
    if (Test-Path $real) {
        . $real
        Write-Verbose "Loaded production config from $real"
    } elseif (Test-Path $example) {
        . $example
        Write-Warning "No config.ps1 found; using example-config.ps1 placeholder values. Copy it to config.ps1 and edit before production use."
    } else {
        throw "No configuration file found in $ConfigDir."
    }
}

# Append a timestamped line to a log file + emit it to the stream chosen.
function Write-Log {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$Message,
        [string]$LogPath = "$PSScriptRoot\..\..\reports\toolkit.log",
        [ValidateSet("INFO","WARN","ERROR")] [string]$Level = "INFO"
    )
    Ensure-Directory (Split-Path $LogPath -Parent)
    $line = "[{0:s}] [{1}] {2}" -f (Get-Date), $Level, $Message
    Add-Content -Path $LogPath -Value $line -Encoding UTF8
    switch ($Level) {
        "ERROR" { Write-Error $line }
        "WARN"  { Write-Warning $line }
        default { Write-Verbose $line }
    }
}

# Export arbitrary objects to the requested format. Centralises report
# writing so every script emits consistent on-disk artifacts.
function Export-Report {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Data,
        [Parameter(Mandatory)] [string]$Name,
        [ValidateSet("CSV","JSON","HTML")] [string]$Format = "CSV",
        [string]$OutDir = "$PSScriptRoot\..\..\reports"
    )
    Ensure-Directory $OutDir
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $file  = Join-Path $OutDir ("{0}-{1}.{2}" -f $Name, $stamp, $Format.ToLower())
    switch ($Format) {
        "CSV"  { $Data | Export-Csv -Path $file -NoTypeInformation -Encoding UTF8 }
        "JSON" { $Data | ConvertTo-Json -Depth 5 | Set-Content -Path $file -Encoding UTF8 }
        "HTML" { $Data | ConvertTo-Html -Property * | Set-Content -Path $file -Encoding UTF8 }
    }
    Write-Log "Exported $Format report -> $file"
    return $file
}

Export-ModuleMember -Function Ensure-Directory, Import-ToolConfig, Write-Log, Export-Report