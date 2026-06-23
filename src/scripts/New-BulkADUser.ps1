# --------------------------------------------------------------------------
# Purpose : Bulk-create Active Directory user accounts from a CSV file.
#           Each row defines FirstName,LastName,UserName,Department,Title,Path.
#           The new account is enabled, assigned a temp password, and forced
#           to change it at next logon.
# Usage   : .\New-BulkADUser.ps1 -CsvPath .\bulk-users.csv [-DryRun]
# Example : .\New-BulkADUser.ps1 -CsvPath C:\imports\users.csv -DryRun
# Requires: ActiveDirectory PowerShell module + appropriate AD rights.
# --------------------------------------------------------------------------
[CmdletBinding(SupportsShouldProcess, ConfirmImpact='Medium')]
param(
    # Path to the CSV containing the users to create.
    [Parameter(Mandatory)] [string]$CsvPath,

    # Target domain controller. Optional; uses a discoverable DC when omitted.
    [string]$Server,

    # Validate the CSV and simulate creation without writing to AD.
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

# --- Import shared helpers + runtime configuration ------------------------
Import-Module "$PSScriptRoot\..\modules\HelpdeskUtils.psm1"
Import-ToolConfig

try {
    if (-not (Test-Path $CsvPath)) { throw "CSV file not found: $CsvPath" }
    if (-not (Get-Module -ListAvailable -Name ActiveDirectory)) {
        Write-Host ""
        Write-Host "ERROR: The ActiveDirectory PowerShell module is not installed." -ForegroundColor Red
        Write-Host ""
        Write-Host "To install it, run one of the following:" -ForegroundColor Yellow
        Write-Host "  Option 1 (Windows 10/11):"
        Write-Host "    Add-WindowsCapability -Online -Name 'Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0'"
        Write-Host ""
        Write-Host "  Option 2 (Server):"
        Write-Host "    Install-WindowsFeature RSAT-AD-PowerShell"
        Write-Host ""
        Write-Host "You must also be joined to an Active Directory domain." -ForegroundColor Yellow
        exit 1
    }
    Import-Module ActiveDirectory -ErrorAction Stop

    # --- Parse + validate the input file ---------------------------------
    $users = Import-Csv -Path $CsvPath
    if (-not $users) { throw "CSV is empty or unreadable: $CsvPath" }

    # Counter for a concise summary at the end.
    $created = 0; $skipped = 0; $failed = 0

    foreach ($u in $users) {
        # Basic row validation -- missing fields are non-fatal warnings.
        if ([string]::IsNullOrWhiteSpace($u.UserName)) {
            Write-Log "Row missing UserName -- skipped." -Level WARN
            $skipped++; continue
        }

        # Compose display name + UPN from the row's domain default.
        $displayName = "{0} {1}" -f $u.FirstName, $u.LastName
        $upn         = "{0}@{1}" -f $u.UserName, $script:DefaultDomain
        $targetPath = if ($u.Path) { $u.Path } else { $script:DefaultUserPath }

        # Build the splat once so DryRun and real creation stay identical.
        $newUserParams = @{
            Name              = $displayName
            GivenName         = $u.FirstName
            Surname           = $u.LastName
            SamAccountName    = $u.UserName
            UserPrincipalName = $upn
            Department        = $u.Department
            Title             = $u.Title
            Path              = $targetPath
            AccountPassword   = $script:DefaultTempPassword
            Enabled           = $true
            ChangePasswordAtLogon = $true
        }
        if ($Server) { $newUserParams['Server'] = $Server }

        try {
            if ($DryRun) {
                Write-Log "[DryRun] Would create: $displayName ($upn) in $targetPath"
            } elseif ($PSCmdlet.ShouldProcess($displayName, "Create AD user")) {
                New-ADUser @newUserParams -ErrorAction Stop
                Write-Log "Created user: $displayName ($upn)"
            }
            $created++
        } catch {
            # One bad row must not abort the whole import.
            Write-Log "Failed to create $($u.UserName): $($_.Exception.Message)" -Level ERROR
            $failed++
        }
    }

    # --- Final summary ---------------------------------------------------
    $summary = [pscustomobject]@{
        Total   = $users.Count
        Created = $created
        Skipped = $skipped
        Failed  = $failed
        DryRun  = $DryRun.IsPresent
    }
    Export-Report -Data $summary -Name "bulk-ad-user-summary" -Format JSON
    Write-Host ("Done. Created={0} Skipped={1} Failed={2}" -f $created, $skipped, $failed)
}
catch {
    Write-Log "Bulk AD user import aborted: $($_.Exception.Message)" -Level ERROR
    Write-Error $_
    exit 1
}