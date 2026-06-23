# --------------------------------------------------------------------------
# Purpose : Reset the password for one or more Active Directory user accounts
#           and immediately force a password change at next logon. Produces a
#           timestamped JSON audit record so helpdesk activity is traceable.
# Usage   : .\Reset-UserPassword.ps1 -Identity jsmith -NewPassword (Read-Host -AsSecureString)
# Example : 'jsmith','adoe' | .\Reset-UserPassword.ps1 -NewPassword $tmp
# Requires: ActiveDirectory PowerShell module + "Reset Password" AD permission.
# --------------------------------------------------------------------------
[CmdletBinding(SupportsShouldProcess, ConfirmImpact='High')]
param(
    # SamAccountName / DistinguishedName / UPN of user(s) to reset.
    [Parameter(Mandatory, ValueFromPipeline)] [string[]]$Identity,

    # The new password. Accepts a SecureString so plaintext never lingers.
    [Parameter(Mandatory)] [securestring]$NewPassword,

    # Target domain controller (optional).
    [string]$Server
)
begin {
    $ErrorActionPreference = 'Stop'
    Import-Module "$PSScriptRoot\..\modules\HelpdeskUtils.psm1" -ErrorAction Stop
    Import-Module ActiveDirectory -ErrorAction Stop
    $audit = @()
}
process {
    foreach ($id in $Identity) {
        try {
            $setParams = @{
                Identity    = $id
                Reset       = $true
                NewPassword = $NewPassword
                ErrorAction = 'Stop'
            }
            if ($Server) { $setParams['Server'] = $Server }

            if ($PSCmdlet.ShouldProcess($id, "Reset AD password")) {
                Set-ADAccountPassword @setParams

                # Force rotation at next logon for security hygiene.
                Set-ADUser -Identity $id -ChangePasswordAtLogon $true -ErrorAction Stop

                $audit += [pscustomobject]@{
                    Identity = $id
                    ResetBy  = $env:USERNAME
                    At       = (Get-Date)
                    Status   = "Success"
                }
                Write-Log "Password reset for '$id' by $($env:USERNAME)."
            }
        } catch {
            $audit += [pscustomobject]@{
                Identity = $id
                ResetBy  = $env:USERNAME
                At       = (Get-Date)
                Status   = "Failed: $($_.Exception.Message)"
            }
            Write-Log "Password reset failed for '$id': $($_.Exception.Message)" -Level ERROR
        }
    }
}
end {
    if ($audit) {
        $file = Export-Report -Data $audit -Name "password-reset-audit" -Format JSON
        Write-Host "Audit written to $file"
    }
}