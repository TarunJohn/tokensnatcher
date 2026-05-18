# Incident Response Playbook: Confirmed AiTM Token Theft

Activate this playbook when one or more of the following is true:

- Detection 14 (risky sign in + mailbox activity) fires for a user
- Detection 03 (session reuse from new IP) fires AND user did not travel
- Detection 06 (hidden inbox rule) fires AND user did not create the rule
- User reports an account compromise after clicking a phishing link

This is a 9 step runbook. The first 4 steps are containment and must complete within 30 minutes. The remaining 5 are eradication, recovery, and lessons learned.

---

## Step 1 — Confirm the incident (5 min)

**Goal:** Verify the alert is true positive before disrupting the user.

```kql
SigninLogs
| where UserPrincipalName == "<affected_user>"
| where TimeGenerated > ago(24h)
| project TimeGenerated, IPAddress, Location_countryOrRegion = tostring(LocationDetails.countryOrRegion), UserAgent, ResultType, RiskLevelAggregated, AppDisplayName
| order by TimeGenerated desc
```

**Check for:**
- Two or more distinct countries within an impossible travel window
- A datacenter ASN appearing in the sign in history
- A sudden change in user agent string
- Identity Protection risk level High

If at least 2 of the above are true, proceed to Step 2. If unclear, contact the user out of band (phone, not email) to confirm sign in activity.

---

## Step 2 — Revoke sessions immediately (5 min)

**Goal:** Kill all active sessions before the attacker can read more or persist further.

**Via PowerShell:**

```powershell
Connect-MgGraph -Scopes "User.RevokeSessions.All"
Revoke-MgUserSignInSession -UserId "<affected_user>"
```

**Or via portal:**

Entra ID → Users → select user → "Revoke sessions"

This invalidates all refresh tokens. The attacker's stolen cookie stops working within minutes (sometimes up to 1 hour due to CAE propagation delay). If CAE is enabled, the kill is near instant.

---

## Step 3 — Reset password and re register MFA (5 min)

**Goal:** Stop the attacker from regaining access via the original credential or stolen secrets.

1. Force password reset at next sign in
2. Delete all MFA methods (Authenticator, phone, alternate email)
3. Require user to re register MFA from a known good device when they next sign in
4. Where possible, register a FIDO2 key or passkey for the user as the primary method

```powershell
# Reset password
$user = Get-MgUser -UserId "<affected_user>"
Update-MgUser -UserId $user.Id -PasswordProfile @{ ForceChangePasswordNextSignIn = $true; Password = "<temporary_strong_password>" }

# Delete authenticator methods
Get-MgUserAuthenticationMicrosoftAuthenticatorMethod -UserId $user.Id | ForEach-Object {
    Remove-MgUserAuthenticationMicrosoftAuthenticatorMethod -UserId $user.Id -MicrosoftAuthenticatorAuthenticationMethodId $_.Id
}
```

---

## Step 4 — Block the attacker infrastructure (15 min)

**Goal:** Prevent re entry from the same source and protect other users.

1. Extract the attacker IPs from the sign in log
2. Add to Conditional Access "Named Locations" as blocked
3. Add the AiTM proxy domain to Defender for O365 tenant block list
4. Submit the phishing URL to Microsoft via Defender XDR submission portal
5. Search for the same URL across all user mailboxes:

```kql
EmailUrlInfo
| where Url contains "<attacker_domain>"
| join EmailEvents on NetworkMessageId
| project Timestamp, RecipientEmailAddress, SenderFromAddress, Subject, Url, DeliveryAction
```

For every recipient, check whether they clicked the URL (use UrlClickEvents). Treat clickers as potential additional victims and run this playbook for each.

---

## Step 5 — Eradicate persistence (15 min)

**Goal:** Find and remove every persistence mechanism the attacker may have established.

**5a. Enumerate and remove inbox rules:**

```powershell
Connect-ExchangeOnline -UserPrincipalName "<your_admin_upn>"
Get-InboxRule -Mailbox "<affected_user>" | Format-List Name, Description, Enabled, MoveToFolder, ForwardTo, RedirectTo
# Review carefully, then remove any rule that did not exist before the incident
Remove-InboxRule -Mailbox "<affected_user>" -Identity "<rule_name>" -Confirm:$false
```

**5b. Check mailbox forwarding:**

```powershell
Get-Mailbox "<affected_user>" | Format-List ForwardingAddress, ForwardingSmtpAddress, DeliverToMailboxAndForward
# Clear if attacker set:
Set-Mailbox "<affected_user>" -ForwardingAddress $null -ForwardingSmtpAddress $null
```

**5c. Audit OAuth consents:**

```powershell
Get-MgUserOauth2PermissionGrant -UserId "<affected_user>" | Format-List ClientId, Scope, ConsentType
# Revoke any consent the user does not recognize
Remove-MgOauth2PermissionGrant -OAuth2PermissionGrantId "<grant_id>"
```

**5d. Check for device registrations:**

```powershell
Get-MgUserRegisteredDevice -UserId "<affected_user>" | Format-List DisplayName, OperatingSystem, RegistrationDateTime, ApproximateLastSignInDateTime
# Remove any device the user does not recognize
```

---

## Step 6 — Assess data access (30 min)

**Goal:** Determine what the attacker actually read or exfiltrated.

```kql
OfficeActivity
| where TimeGenerated > ago(7d)
| where UserId == "<affected_user>"
| where Operation in ("MailItemsAccessed", "MoveToDeletedItems", "SoftDelete", "HardDelete", "Send")
| where ClientIPAddress in (<attacker_ips>)
| project TimeGenerated, Operation, ClientIPAddress, ClientInfoString, Item_Subject = tostring(Item.Subject), Folders
| order by TimeGenerated asc
```

Bucket the activity:

- **Read only:** Limit to the items the attacker viewed. Determine sensitivity.
- **Forward / Send:** Attacker may have exfiltrated by sending mail to external address. Check sent items.
- **Move / Delete:** Attacker may have hidden replies from the user. Recover from recoverable items folder.

If any item touched was:
- Financial (wire instructions, banking, payroll)
- PII or PHI
- Trade secrets or M&A
- Customer data subject to GDPR, HIPAA, PCI, SOX, GLBA, CCPA

...escalate to legal and compliance immediately. Notification obligations may apply.

---

## Step 7 — Threat hunt for additional victims (60 min)

**Goal:** Confirm the attacker did not compromise other accounts using the same kit.

Run these hunts:

**Same attacker IP, different user:**
```kql
SigninLogs
| where IPAddress in (<attacker_ips>)
| where ResultType == 0
| where UserPrincipalName != "<affected_user>"
| project TimeGenerated, UserPrincipalName, IPAddress, UserAgent, RiskLevelAggregated
| order by TimeGenerated desc
```

**Same phishing URL, all recipients:**
```kql
UrlClickEvents
| where Url contains "<attacker_domain>"
| project Timestamp, AccountUpn, Url, ActionType, IsClickedThrough
```

**Same lookalike domain pattern:**
Use DomainTools or passive DNS to identify other domains registered by the same actor.

For every user with a hit, run this playbook from Step 1.

---

## Step 8 — Communicate (30 min)

**To the affected user:**

> Subject: Security action required on your account
>
> Hi [user],
>
> Our security team detected unauthorized access to your Microsoft 365 account today. We took these protective steps on your behalf:
>
> - All sessions were revoked
> - Password was reset (temporary password sent separately)
> - MFA methods were removed and need to be re registered
> - Suspicious inbox rules and forwarding were removed
>
> When you sign in next, please:
> 1. Use the temporary password we provided
> 2. Set a new password (something you have never used before)
> 3. Re register Microsoft Authenticator from your phone
> 4. Confirm with our team at security@<company>.com that you regained access
>
> Do not click any links in this email until you call us at <number> to verify it is real.

**To leadership (if incident involves sensitive data):**

Use your standard incident notification template. Include:
- What was accessed
- Time window of access
- Containment status
- Whether notification obligations are triggered

---

## Step 9 — Lessons learned (within 5 business days)

Hold a 30 minute post incident review. Capture:

1. **Timeline:** First signal to containment, in minutes
2. **Root cause:** How did the attacker get in (which user, which lure, which method)
3. **Detection efficacy:** Which detection caught it, which should have caught it earlier
4. **Containment efficacy:** How long from detection to revoke
5. **Process gaps:** What slowed the analyst down
6. **Tooling gaps:** What query or visibility would have helped
7. **Architecture gaps:** What CA policy or MFA control would have prevented entry

Update the playbook based on what you learned. AiTM technique evolves quarterly. Your runbook should too.

---

## Appendix: Tooling required

- Microsoft Graph PowerShell SDK
- Exchange Online PowerShell V3 module
- Sentinel workspace contributor access (for KQL hunts)
- Defender XDR access (for URL submissions and IOC hunts)
- A jump host or admin workstation with these pre installed (do not run from the affected user's machine)
