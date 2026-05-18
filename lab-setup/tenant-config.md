# Optional Sandbox Tenant Configuration

If you want to validate the detections against real telemetry rather than the simulation, you can stand up a Microsoft 365 E5 trial tenant. This document covers the minimum config that produces meaningful sign in logs and audit events for the queries in this repo.

This is **completely optional**. The simulation teaches the pattern. A real tenant teaches the false positive shape.

---

## Provisioning

1. Sign up at `https://www.microsoft.com/microsoft-365/business/compare-all-plans` for a Microsoft 365 E5 trial (30 days)
2. Choose a tenant name you will not use in production (e.g. `tokensnatcherlab.onmicrosoft.com`)
3. Use a fresh credit card or PayPal that you do not mind exposing to Microsoft billing
4. Note the trial end date and either upgrade or let it expire cleanly

---

## Minimum configuration for detection telemetry

### 1. Enable diagnostic settings

Entra ID → Monitoring → Diagnostic settings → Add diagnostic setting:

- Log categories: SignInLogs, AuditLogs, NonInteractiveUserSignInLogs, ServicePrincipalSignInLogs, ManagedIdentitySignInLogs, ADFSSignInLogs, RiskyUsers, UserRiskEvents
- Destination: Send to Log Analytics workspace

This is what populates `SigninLogs`, `AuditLogs`, `AADNonInteractiveUserSignInLogs`, `AADRiskyUsers`, `AADUserRiskEvents` tables in Sentinel.

### 2. Enable unified audit log

Microsoft Purview compliance portal → Audit → Start recording user and admin activity.

This populates `OfficeActivity` table.

### 3. Enable mailbox auditing

```powershell
Connect-ExchangeOnline -UserPrincipalName <admin>@<tenant>.onmicrosoft.com
Set-OrganizationConfig -AuditDisabled $false
Get-Mailbox -ResultSize Unlimited | Set-Mailbox -AuditEnabled $true
```

Mailbox audit is on by default in most tenants but it is worth confirming.

### 4. Enable MailItemsAccessed

This requires Microsoft 365 E5 or equivalent. It generates the high signal events that detection 05 depends on.

```powershell
Get-Mailbox -ResultSize Unlimited | Set-Mailbox -AuditEnabled $true -AuditOwner @{Add="MailItemsAccessed"}
```

### 5. Connect Sentinel

If using Sentinel:

- Create a Log Analytics workspace
- Add Microsoft Sentinel to that workspace
- Enable these data connectors:
  - Microsoft Entra ID
  - Microsoft Entra ID Protection
  - Office 365
  - Microsoft Defender XDR

Allow 24 hours for initial data to populate.

---

## Sample users for testing

Create a few sample accounts so the queries have signal to chew on:

```powershell
$tenant = "tokensnatcherlab.onmicrosoft.com"
1..5 | ForEach-Object {
    $params = @{
        AccountEnabled = $true
        DisplayName = "Test User $_"
        MailNickname = "testuser$_"
        UserPrincipalName = "testuser$_@$tenant"
        PasswordProfile = @{
            ForceChangePasswordNextSignIn = $false
            Password = "TempPass$(Get-Random -Maximum 99999)!"
        }
    }
    New-MgUser @params
}
```

Assign each test user an E5 license:

```powershell
$skuId = (Get-MgSubscribedSku | Where-Object SkuPartNumber -eq "SPE_E5").SkuId
Get-MgUser | Where-Object { $_.UserPrincipalName -like "testuser*" } | ForEach-Object {
    Set-MgUserLicense -UserId $_.Id -AddLicenses @{ SkuId = $skuId } -RemoveLicenses @()
}
```

Sign in as each test user once from a normal browser so they have baseline activity.

---

## Generating signal for the detections

To watch detections fire in a controlled way:

**For atypical travel:**
- Sign in from your normal IP
- Connect to a VPN that exits in a different country
- Sign in again within 10 minutes
- Wait 15 minutes for the detection to surface

**For suspicious inbox rule:**
- Sign in as a test user via OWA
- Create an inbox rule named "..." that moves messages containing "phishing" to RSS Feeds
- Wait for the detection to fire

**For external forwarding:**
- Create an inbox rule that forwards to an external Gmail address (Microsoft's outbound spam policy may block this; you may need to permit it temporarily on the test user)
- Wait for the detection to fire

**For OAuth consent:**
- Build a minimal Entra ID app registration with Mail.Read scope
- Have a test user grant consent
- Wait for the detection to fire

Do **not** test on real users. Do **not** use credentials that are valid in any production environment.

---

## Cost expectations

- Microsoft 365 E5 trial: free for 30 days, then $57 per user per month
- Azure Log Analytics: charges per GB ingested, typically under $5 per month for a lab tenant
- Sentinel: charges per GB analyzed, same workspace as Log Analytics

Total expected lab cost: under $10 for the trial period if you tear down after.

See `teardown.md` for cleanup steps when you are done.
