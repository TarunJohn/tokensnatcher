# Containment Checklist: AiTM Token Theft

A one page reference for SOC analysts. Print it. Put it on the wall. Use it during a live incident.

---

## 30 minute containment window

```
[ ] 00:00  Alert received. Page on call.
[ ] 00:05  Confirm true positive via sign in log review
[ ] 00:10  Revoke all sessions:  Revoke-MgUserSignInSession -UserId <user>
[ ] 00:15  Force password reset and remove MFA methods
[ ] 00:20  Block attacker IPs at Conditional Access named locations
[ ] 00:25  Block attacker domain in Defender for O365 tenant block list
[ ] 00:30  Submit URL to Microsoft via XDR submission portal
```

If you finish the above within 30 minutes, AiTM impact is typically contained to whatever the attacker read in the first few minutes.

---

## Critical questions to answer in the next hour

```
[ ] Did the attacker create any inbox rules?
[ ] Did the attacker forward mail externally?
[ ] Did the attacker grant OAuth consent to any apps?
[ ] Did the attacker send mail from the account?
[ ] Did the attacker register a device?
[ ] Did the attacker access mail other than their own?
[ ] What sensitive content did they read?
[ ] Were any other users targeted with the same phishing URL?
[ ] Did any other user click the URL?
[ ] Is the attacker IP active against any other account right now?
```

---

## PowerShell quick reference

```powershell
# Revoke sessions
Revoke-MgUserSignInSession -UserId "<user>"

# Force password reset
Update-MgUser -UserId "<user>" -PasswordProfile @{ ForceChangePasswordNextSignIn = $true; Password = "<temp>" }

# Enumerate inbox rules
Get-InboxRule -Mailbox "<user>" | Format-List Name, Enabled, ForwardTo, RedirectTo, MoveToFolder, SubjectContainsWords

# Remove suspicious rule
Remove-InboxRule -Mailbox "<user>" -Identity "<rule_name>" -Confirm:$false

# Check forwarding on mailbox object
Get-Mailbox "<user>" | Format-List ForwardingAddress, ForwardingSmtpAddress

# Clear forwarding
Set-Mailbox "<user>" -ForwardingAddress $null -ForwardingSmtpAddress $null

# List OAuth consents
Get-MgUserOauth2PermissionGrant -UserId "<user>"

# Remove OAuth consent
Remove-MgOauth2PermissionGrant -OAuth2PermissionGrantId "<grant_id>"

# Find other users who got the same email
# (run in Sentinel or XDR Advanced Hunting)
EmailEvents
| where SenderFromAddress contains "<attacker_sender>"
| project Timestamp, RecipientEmailAddress, Subject, DeliveryAction
```

---

## Red flags that escalate to incident commander

Any one of these means stop, page the IC, and treat this as a major incident:

```
[ ] Attacker accessed mailbox of a finance or executive user
[ ] Outbound mail was sent from the compromised account to external recipients
[ ] More than one user is confirmed compromised
[ ] The attacker IP appears in sign in logs for any privileged account
[ ] Data subject to regulatory notification was accessed
[ ] The attacker established device registration or app consent persistence
[ ] More than 4 hours elapsed between attacker first sign in and detection
```

---

## Do not do

```
[X] Do not delete the affected user account. You need it for forensics.
[X] Do not just disable MFA. Remove all methods and require re registration.
[X] Do not block only the IP. Block the domain and submit the URL too.
[X] Do not assume the attacker is gone after revoking sessions. Check OAuth.
[X] Do not investigate from the affected user's machine. Use a jump host.
[X] Do not email the user from a normal channel. Call them.
[X] Do not close the incident until lessons learned are captured.
```
