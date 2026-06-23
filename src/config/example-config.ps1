# IT Helpdesk Toolkit -- example configuration for production use
# --------------------------------------------------------------------------
# Purpose: Central, environment-specific settings shared by all scripts.
#          Copy this file to "config.ps1" and edit values for your domain.
#          NEVER commit a populated config.ps1 -- it has been added to
#          .gitignore. Keep credentials out of source control entirely.
# --------------------------------------------------------------------------

# Active Directory container where new user accounts are created by default.
$script:DefaultUserPath = "OU=Users,OU=Corp,DC=contoso,DC=com"

# Default password assigned to bulk-created users. The user is forced to
# change it at first logon, so this value can be a well-known temporary
# string but SHOULD be overridden in your real config.ps1.
$script:DefaultTempPassword = (ConvertTo-SecureString "TempP@ssw0rd!" -AsPlainText -Force)

# Default domain NetBIOS / UPN suffix used when constructing userPrincipalName.
$script:DefaultDomain = "contoso.com"

# Output folder for generated reports (health checks, inventory, etc.).
$script:ReportOutputPath = "$PSScriptRoot\..\..\reports"

# Optional: SMTP relay settings used by health-check alerting helpers.
$script:SmtpServer = "smtp.contoso.com"
$script:SmtpFrom   = "helpdesk@contoso.com"
$script:AlertRecipient = "it-alerts@contoso.com"