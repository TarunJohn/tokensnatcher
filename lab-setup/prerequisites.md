# Lab Prerequisites

What you need to get the most out of TokenSnatcher.

---

## To run the simulation only

**Required:**
- A modern web browser (Chrome, Edge, Firefox, Safari, all current)

**Optional but nice:**
- A laptop you can present from (the dual panel layout is built for a 16:9 display)
- A second monitor if you want to read the docs while the sim plays

That is it. The simulation is a single HTML file with no external dependencies.

---

## To deploy the detections

**Microsoft Sentinel path:**

- An Azure subscription with a Sentinel workspace
- Contributor role on the workspace
- Log Analytics workspace receiving:
  - Entra ID sign in logs (Diagnostic settings → Sign in logs → Send to workspace)
  - Office 365 management activity (Sentinel Data connectors → Office 365 → enable Exchange and SharePoint)
  - Identity Protection signals (Sentinel Data connectors → Microsoft Entra ID Protection)

**Defender XDR path:**

- Microsoft 365 E5 or equivalent licensing
- Security Administrator or Security Operator role
- Advanced Hunting access in the Microsoft Defender portal

**Splunk path:**

- A Splunk Enterprise or Cloud deployment
- Microsoft 365 Add-on for Splunk installed and ingesting management activity
- Splunk Add-on for Microsoft Azure ingesting Entra ID sign in logs

---

## To follow the IR playbook

PowerShell modules required on your admin workstation or jump host:

```powershell
Install-Module Microsoft.Graph -Scope CurrentUser
Install-Module ExchangeOnlineManagement -Scope CurrentUser
Install-Module Az -Scope CurrentUser   # for Sentinel hunts
```

Permissions required (RBAC roles):

- Global Reader (minimum) for read only investigation
- Security Administrator for revoke sessions and password resets
- Exchange Administrator for inbox rule and forwarding remediation
- Application Administrator for OAuth consent revocation

For most SOC analysts, a "Security Operator" custom role with just the actions needed is preferable to assigning full admin roles.

---

## Optional: a sandbox tenant

If you want to test detections against real telemetry rather than the simulation, you can spin up a Microsoft 365 E5 trial tenant. See `tenant-config.md` for the minimal configuration that makes detections meaningful.

This is not required for using the repo. The simulation provides 90% of the training value at 0% of the setup cost.

---

## Licensing matrix for detection coverage

| Detection | Requires |
|---|---|
| 01 to 04 (sign in based) | Entra ID Free with audit log ingestion to a SIEM |
| 05 (MailItemsAccessed) | M365 E5 or G5 or equivalent (E3 does not generate this event) |
| 06 to 08 (mailbox + OAuth) | M365 E3 or higher |
| 09 to 11 (Sigma + Splunk) | Any SIEM that supports the relevant queries |
| 12 (datacenter ASN) | Sentinel with Entra ID sign in logs |
| 13 (MFA claim) | Entra ID P1 minimum, P2 recommended for Identity Protection signals |
| 14 (correlated) | Sentinel with both sign in and audit log ingestion |

If you do not have E5, you can still run detections 01 to 04 and 06 to 08. Detection 14 is the most valuable, so prioritize getting E5 for at least your sensitive users.
