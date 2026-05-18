# Lab Teardown

Clean up cleanly after a sandbox tenant test run. Skipping this leaves billing surprises.

---

## If you stood up an M365 E5 trial tenant

**1. Cancel the trial before day 30**

Microsoft 365 admin center → Billing → Your products → select the E5 trial → Cancel subscription.

This stops the auto convert to paid at trial end.

**2. Delete test users**

```powershell
Get-MgUser | Where-Object { $_.UserPrincipalName -like "testuser*" } | ForEach-Object {
    Remove-MgUser -UserId $_.Id
}
```

**3. Remove app registrations**

If you created any Entra ID app registrations for OAuth testing:

```powershell
Get-MgApplication -Filter "displayName eq 'Your Test App'" | ForEach-Object {
    Remove-MgApplication -ApplicationId $_.Id
}
```

**4. Delete the tenant (optional)**

Microsoft does not allow immediate tenant deletion. The cleanup process:

- Cancel all subscriptions
- Remove all users except the global admin
- Wait 30 days
- Then delete the tenant via Entra ID → Properties → Manage tenants → Delete

If you do not need to fully delete, leaving the tenant idle costs nothing.

---

## If you only deployed detections to an existing Sentinel workspace

**1. Disable or delete analytics rules**

Sentinel → Configuration → Analytics → find each rule you added → Delete or Disable.

**2. Confirm no automation playbooks are still active**

Sentinel → Configuration → Automation → review automation rules → remove any that reference deleted analytics rules.

**3. Confirm no impact to other detections**

If you renamed or modified shared queries, restore them.

---

## If you ran the simulation only

Nothing to clean up. The HTML file is read only. Close the browser tab.

---

## Data retention reminders

If you collected any audit data during the lab in a real workspace, it is retained per your workspace retention policy (default 30 days, up to 730 days). Lab data mixed with production telemetry can show up in real investigations later. If this is a concern:

- Use a dedicated workspace for lab testing
- Set retention to the minimum needed
- Document the workspace as "lab" in your asset inventory

---

## Cost reconciliation

After teardown, check:

- Microsoft 365 billing portal: no recurring subscriptions
- Azure cost management: no Log Analytics ingestion charges accumulating from a workspace you forgot
- Defender XDR: no licenses still assigned to test users

A clean teardown should result in zero ongoing charges within 24 hours.
