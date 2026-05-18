<#
.SYNOPSIS
    TokenSnatcher IR helper: Revoke sessions and contain an AiTM compromise.

.DESCRIPTION
    Automates the first 4 steps of the AiTM incident response playbook for a
    specified user. Revokes all sessions, forces password reset, removes MFA
    methods, and enumerates persistence artifacts (inbox rules, forwarding,
    OAuth consents).

    Run this from a hardened jump host with Security Administrator and Exchange
    Administrator roles. Do not run from the affected user's machine.

.PARAMETER UserPrincipalName
    The UPN of the compromised user.

.PARAMETER WhatIf
    Show what would be done without making changes.

.PARAMETER SkipPasswordReset
    Skip the password reset step (use if password is already reset out of band).

.EXAMPLE
    .\revoke-sessions.ps1 -UserPrincipalName jdoe@contoso.com

.EXAMPLE
    .\revoke-sessions.ps1 -UserPrincipalName jdoe@contoso.com -WhatIf

.NOTES
    Required modules: Microsoft.Graph, ExchangeOnlineManagement
    Required scopes: User.ReadWrite.All, Directory.ReadWrite.All,
                     User.RevokeSessions.All, UserAuthenticationMethod.ReadWrite.All
    Author: TokenSnatcher Project
    Version: 1.0
#>

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [string]$UserPrincipalName,

    [Parameter()]
    [switch]$SkipPasswordReset
)

$ErrorActionPreference = "Stop"
$report = @{
    User              = $UserPrincipalName
    Timestamp         = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
    SessionsRevoked   = $false
    PasswordReset     = $false
    MfaRemoved        = $false
    InboxRules        = @()
    ForwardingFound   = $null
    OAuthGrants       = @()
    DevicesRegistered = @()
    Errors            = @()
}

function Write-Section($message) {
    Write-Host ""
    Write-Host ("=" * 70) -ForegroundColor DarkGray
    Write-Host $message -ForegroundColor Cyan
    Write-Host ("=" * 70) -ForegroundColor DarkGray
}

function Write-Action($message) {
    Write-Host "[+] $message" -ForegroundColor Green
}

function Write-Warn($message) {
    Write-Host "[!] $message" -ForegroundColor Yellow
}

function Write-Err($message) {
    Write-Host "[X] $message" -ForegroundColor Red
}

# ---------------------------------------------------------------------------
# Step 0: Connect
# ---------------------------------------------------------------------------
Write-Section "TokenSnatcher IR Helper // $UserPrincipalName"
Write-Host "Started: $($report.Timestamp)" -ForegroundColor DarkGray

try {
    Write-Action "Connecting to Microsoft Graph"
    Connect-MgGraph -Scopes @(
        "User.ReadWrite.All",
        "Directory.ReadWrite.All",
        "UserAuthenticationMethod.ReadWrite.All",
        "Policy.Read.All",
        "Device.Read.All"
    ) -NoWelcome

    Write-Action "Connecting to Exchange Online"
    Connect-ExchangeOnline -ShowBanner:$false
}
catch {
    Write-Err "Connection failed: $_"
    exit 1
}

$user = Get-MgUser -Filter "userPrincipalName eq '$UserPrincipalName'" -ErrorAction Stop
if (-not $user) {
    Write-Err "User not found: $UserPrincipalName"
    exit 1
}

# ---------------------------------------------------------------------------
# Step 1: Revoke all sessions
# ---------------------------------------------------------------------------
Write-Section "Step 1: Revoke active sessions"

if ($PSCmdlet.ShouldProcess($UserPrincipalName, "Revoke all sign in sessions")) {
    try {
        Revoke-MgUserSignInSession -UserId $user.Id | Out-Null
        Write-Action "All refresh tokens revoked"
        $report.SessionsRevoked = $true
    }
    catch {
        Write-Err "Session revoke failed: $_"
        $report.Errors += "RevokeSessions: $_"
    }
}

# ---------------------------------------------------------------------------
# Step 2: Force password reset
# ---------------------------------------------------------------------------
Write-Section "Step 2: Force password reset"

if (-not $SkipPasswordReset) {
    $tempPassword = -join ((65..90) + (97..122) + (48..57) | Get-Random -Count 20 | ForEach-Object { [char]$_ }) + "!"
    if ($PSCmdlet.ShouldProcess($UserPrincipalName, "Reset password and force change at next sign in")) {
        try {
            $passwordProfile = @{
                ForceChangePasswordNextSignIn = $true
                Password = $tempPassword
            }
            Update-MgUser -UserId $user.Id -PasswordProfile $passwordProfile
            Write-Action "Password reset. Temporary password (deliver out of band): $tempPassword"
            $report.PasswordReset = $true
        }
        catch {
            Write-Err "Password reset failed: $_"
            $report.Errors += "PasswordReset: $_"
        }
    }
}
else {
    Write-Warn "Skipping password reset (per -SkipPasswordReset)"
}

# ---------------------------------------------------------------------------
# Step 3: Remove MFA methods
# ---------------------------------------------------------------------------
Write-Section "Step 3: Remove MFA methods"

try {
    $authMethods = Get-MgUserAuthenticationMethod -UserId $user.Id
    Write-Host "Found $($authMethods.Count) authentication methods" -ForegroundColor DarkGray

    foreach ($method in $authMethods) {
        $methodType = $method.AdditionalProperties.'@odata.type'
        if ($methodType -eq "#microsoft.graph.passwordAuthenticationMethod") {
            continue  # password method cannot be removed via API
        }
        if ($PSCmdlet.ShouldProcess($methodType, "Remove auth method")) {
            try {
                switch ($methodType) {
                    "#microsoft.graph.microsoftAuthenticatorAuthenticationMethod" {
                        Remove-MgUserAuthenticationMicrosoftAuthenticatorMethod -UserId $user.Id -MicrosoftAuthenticatorAuthenticationMethodId $method.Id
                    }
                    "#microsoft.graph.phoneAuthenticationMethod" {
                        Remove-MgUserAuthenticationPhoneMethod -UserId $user.Id -PhoneAuthenticationMethodId $method.Id
                    }
                    "#microsoft.graph.softwareOathAuthenticationMethod" {
                        Remove-MgUserAuthenticationSoftwareOathMethod -UserId $user.Id -SoftwareOathAuthenticationMethodId $method.Id
                    }
                    default {
                        Write-Warn "Unhandled method type: $methodType"
                    }
                }
                Write-Action "Removed: $methodType"
            }
            catch {
                Write-Warn "Could not remove $methodType (may require manual cleanup): $_"
            }
        }
    }
    $report.MfaRemoved = $true
}
catch {
    Write-Err "MFA enumeration failed: $_"
    $report.Errors += "MfaRemoval: $_"
}

# ---------------------------------------------------------------------------
# Step 4: Enumerate inbox rules
# ---------------------------------------------------------------------------
Write-Section "Step 4: Enumerate inbox rules (review manually)"

try {
    $rules = Get-InboxRule -Mailbox $UserPrincipalName
    if ($rules) {
        $report.InboxRules = $rules | Select-Object Name, Enabled, MoveToFolder, ForwardTo, RedirectTo, SubjectContainsWords, BodyContainsWords, FromAddressContainsWords, DeleteMessage, MarkAsRead
        Write-Host "Found $($rules.Count) inbox rules:" -ForegroundColor Yellow
        $report.InboxRules | Format-Table -AutoSize
        Write-Warn "Review each rule. Remove suspicious rules with: Remove-InboxRule -Mailbox '$UserPrincipalName' -Identity '<name>' -Confirm:`$false"
    }
    else {
        Write-Action "No inbox rules found"
    }
}
catch {
    Write-Err "Inbox rule enumeration failed: $_"
    $report.Errors += "InboxRules: $_"
}

# ---------------------------------------------------------------------------
# Step 5: Check forwarding
# ---------------------------------------------------------------------------
Write-Section "Step 5: Check mailbox forwarding"

try {
    $mbx = Get-Mailbox $UserPrincipalName | Select-Object ForwardingAddress, ForwardingSmtpAddress, DeliverToMailboxAndForward
    $report.ForwardingFound = $mbx
    if ($mbx.ForwardingAddress -or $mbx.ForwardingSmtpAddress) {
        Write-Warn "FORWARDING DETECTED:"
        $mbx | Format-List
        Write-Warn "Clear with: Set-Mailbox '$UserPrincipalName' -ForwardingAddress `$null -ForwardingSmtpAddress `$null"
    }
    else {
        Write-Action "No forwarding configured"
    }
}
catch {
    Write-Err "Forwarding check failed: $_"
    $report.Errors += "Forwarding: $_"
}

# ---------------------------------------------------------------------------
# Step 6: Check OAuth grants
# ---------------------------------------------------------------------------
Write-Section "Step 6: Enumerate OAuth permission grants"

try {
    $grants = Get-MgUserOauth2PermissionGrant -UserId $user.Id
    if ($grants) {
        $report.OAuthGrants = $grants | Select-Object ClientId, ResourceId, Scope, ConsentType
        Write-Host "Found $($grants.Count) OAuth grants:" -ForegroundColor Yellow
        $report.OAuthGrants | Format-Table -AutoSize
        Write-Warn "Review and revoke unrecognized grants with: Remove-MgOauth2PermissionGrant -OAuth2PermissionGrantId '<id>'"
    }
    else {
        Write-Action "No OAuth grants found"
    }
}
catch {
    Write-Err "OAuth grant enumeration failed: $_"
    $report.Errors += "OAuth: $_"
}

# ---------------------------------------------------------------------------
# Step 7: Check device registrations
# ---------------------------------------------------------------------------
Write-Section "Step 7: Check registered devices"

try {
    $devices = Get-MgUserRegisteredDevice -UserId $user.Id
    if ($devices) {
        $report.DevicesRegistered = $devices | Select-Object DisplayName, OperatingSystem, RegistrationDateTime, ApproximateLastSignInDateTime, TrustType
        Write-Host "Found $($devices.Count) registered devices:" -ForegroundColor Yellow
        $report.DevicesRegistered | Format-Table -AutoSize
        Write-Warn "Review any device the user does not recognize."
    }
    else {
        Write-Action "No registered devices"
    }
}
catch {
    Write-Err "Device enumeration failed: $_"
    $report.Errors += "Devices: $_"
}

# ---------------------------------------------------------------------------
# Final report
# ---------------------------------------------------------------------------
Write-Section "Containment summary"

$reportPath = "ir-report-$($UserPrincipalName.Replace('@','_'))-$(Get-Date -Format 'yyyyMMdd-HHmmss').json"
$report | ConvertTo-Json -Depth 6 | Out-File $reportPath
Write-Action "Report saved to: $reportPath"

Write-Host ""
Write-Host "NEXT STEPS:" -ForegroundColor Cyan
Write-Host "  1. Review inbox rules, OAuth grants, and devices listed above"
Write-Host "  2. Remove any artifact the user does not recognize"
Write-Host "  3. Block attacker IPs at Conditional Access named locations"
Write-Host "  4. Submit phishing URL to Microsoft via Defender XDR"
Write-Host "  5. Threat hunt for other users targeted with the same URL"
Write-Host "  6. Run lessons learned review within 5 business days"
Write-Host ""
Write-Host "See playbooks/incident-response.md for the full IR runbook."
