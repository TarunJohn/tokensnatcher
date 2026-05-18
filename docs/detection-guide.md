# Detection Guide

How to deploy, tune, and operate the 14 detections shipped with TokenSnatcher. This document is for detection engineers and SOC tier 2 / tier 3.

---

## Deployment matrix

| Platform | What works | What needs conversion |
|---|---|---|
| Microsoft Sentinel | All 10 KQL files plug and play | Sigma rules need pySigma backend |
| Defender XDR (Advanced Hunting) | KQL queries with minor table renames (SigninLogs becomes IdentityLogonEvents in some cases) | Sigma rules need conversion |
| Splunk | The provided SPL search | KQL needs hand translation, Sigma via sigma-cli |
| Elastic | Sigma rules via pySigma | KQL needs hand translation |
| Chronicle / Google SecOps | Sigma rules via UDM mapping | KQL needs hand translation |

---

## Per detection tuning notes

### 01. Sign in from anonymizing proxy

**File:** `kql/aitm-anonymizer-signin.kql`

**Tuning needed:**
- Populate `corp_vpn_ranges` with your corporate VPN egress CIDRs
- If you use a SASE provider (Zscaler, Netskope, Cloudflare), allowlist their egress ranges
- Identity Protection's anonymizer detection lags 24 to 72 hours behind new infrastructure. Pair with detection 12 (datacenter ASN) for faster signal.

**Expected volume:** Less than 10 alerts per day per 1000 users.

### 02. Atypical travel after sign in

**File:** `kql/atypical-travel.kql`

**Tuning needed:**
- The `max_travel_kmh` is set to 900 (commercial jet). For executives using private aviation, this is fine. For users on cellular networks that GeoIP poorly, false positives can appear when the same physical location resolves to two different cities.
- Consider excluding known cellular carrier ranges if false positive rate is high.

**Expected volume:** 1 to 5 alerts per day per 1000 users. Most are real signal worth investigating.

### 03. Session reuse from new IP

**File:** `kql/session-reuse-new-ip.kql`

**Highest fidelity AiTM signal we have.** SessionId is a strong correlation key. A legitimate user does not normally move a single session across two countries.

**Tuning needed:**
- Mobile users on Wi Fi to LTE handoff can trigger if the cellular IP geolocates to a different region. Exclude common mobile ASNs (e.g. T-Mobile USA, Verizon Wireless) if false positives are a problem.
- For users with mobile Outlook on a different ISP than their laptop, the session ID may diverge per app. Test in your tenant before alerting.

**Expected volume:** Under 1 alert per day per 1000 users when tuned.

### 04. Suspicious user agent

**File:** `kql/suspicious-ua.kql`

**Tuning needed:**
- Many enterprises run Graph SDK based automation against their own tenant. Allowlist service principals and known scripts.
- The PowerShell UA appears legitimately when admins use the Microsoft Graph PowerShell module. Scope this rule to non admin users or exclude admin groups.

**Expected volume:** 5 to 20 alerts per day, mostly automation. The few that are real are extremely high fidelity.

### 05. MailItemsAccessed burst

**File:** `kql/mailitemsaccessed-burst.kql`

**License requirement:** Microsoft 365 E5 / G5 or equivalent. MailItemsAccessed is not generated for lower SKUs.

**Tuning needed:**
- eDiscovery already excluded. Add filters for legal hold operations, mailbox migrations, and IMAP first sync.
- The burst threshold (30 items in 5 min) can be tuned per user role. Heavy email users may legitimately read more.

**Expected volume:** 2 to 10 alerts per day per 1000 users. High signal when paired with detection 14.

### 06. New inbox rule with hidden name

**File:** `kql/new-inbox-rule-hidden.kql`

**Tuning needed:**
- Some legitimate users create rules named with a single character. The hidden name pattern matters more when combined with the keyword filter or hide destination.
- Add company specific brand terms to `suspicious_keywords` (your CEO's name, common internal project codes that attackers might filter on).

**Expected volume:** Less than 5 alerts per day. Most are real.

### 07. External forwarding rule

**File:** `kql/external-forwarding.kql`

**Tuning needed:**
- Populate `internal_domains` with your actual primary and onmicrosoft domains.
- `allowlist_external` should include any approved automatic forwarding addresses (e.g. ticketing systems, archive services).
- Microsoft's default outbound spam policy blocks most external auto forwarding. This rule catches the ones that slip through.

**Expected volume:** Under 1 alert per day in well configured tenants. Every alert deserves review.

### 08. OAuth consent to unverified publisher

**File:** `kql/oauth-unverified-consent.kql`

**Tuning needed:**
- Many legitimate SaaS apps lack publisher verification. Maintain a tenant approved app list.
- Tighten this by restricting user consent to verified publishers via Entra ID consent settings. The KQL becomes a backstop rather than primary defense.

**Expected volume:** 1 to 10 alerts per week depending on tenant size and consent policy maturity.

### 09. Sigma: AiTM kill chain correlated

**File:** `sigma/aitm-token-theft.yml`

Convert with `sigma convert -t <backend>`. Test in your environment first since field names vary by backend.

### 10. Sigma: Suspicious MailItemsAccessed

**File:** `sigma/suspicious-mailitemsaccessed.yml`

Same as above.

### 11. Splunk: AiTM detection

**File:** `splunk/aitm-detection.spl`

**Requires:** Microsoft 365 Add-on for Splunk and Azure Add-on for Splunk.

**Tuning:** Field names and index names will likely differ in your environment. Update the macros at the top.

### 12. Datacenter ASN sign in

**File:** `kql/datacenter-asn-signin.kql`

**Tuning needed:**
- The hosting ASN list is comprehensive but not exhaustive. Add new providers as they emerge (Stark Industries, Aeza, KoDDoS are common 2025 AiTM hosts).
- M365 service IPs themselves resolve to AS8075 (Microsoft). The query already excludes Microsoft service workloads.

**Expected volume:** 5 to 50 alerts per day depending on tenant size and remote work patterns.

### 13. MFA claim mismatch

**File:** `kql/mfa-claim-mismatch.kql`

**Advanced detection.** Useful only if your Conditional Access policies are mature. Documents the inconsistency between policy intent (MFA required) and token claims (MFA missing).

### 14. Risky sign in correlated with mailbox activity

**File:** `kql/risky-signin-mailbox-correlation.kql`

**This is your highest fidelity AiTM detection.** Ship this first. It correlates two signals that must both be true for AiTM:
1. The sign in itself was flagged risky
2. Within 10 minutes, the same user touched their mailbox

False positive rate is near zero when tuned.

---

## Sentinel deployment

For each KQL file:

```
Microsoft Sentinel → Configuration → Analytics → Create → Scheduled query rule
  Query: paste the contents of the .kql file
  Query frequency: 10 minutes
  Query period: 1 hour (for most), 24 hours (for inbox rules and OAuth)
  Threshold: > 0 results
  Entity mapping:
    Account: UserPrincipalName
    IP: IPAddress
  Tactics: per the MITRE mapping at the top of each file
  Severity: per the Severity column in the query output (or default High)
```

Wrap in an automation rule that creates an incident and assigns to your AiTM playbook.

---

## Defender XDR deployment

For each KQL file:

```
Defender XDR → Hunting → Advanced hunting → Create detection rule
  Query: paste the contents
  Frequency: every 1 hour (Continuous if you have it)
  Impacted entities: User, IP
  Alert title: "AiTM kill chain: <phase name>"
  MITRE: per file
```

Note: a few table names differ between Sentinel and Defender XDR (`SigninLogs` becomes `IdentityLogonEvents` for some signal types). Use the platform's IntelliSense to remap as you paste.

---

## Threshold tuning workflow

For each detection, run this exercise in your tenant:

1. Run the query against the last 30 days with the alerting condition removed
2. Sort results by your top noisy users
3. Identify legitimate patterns (VPN ranges, mobile users, automation accounts)
4. Add allowlists or exclusions back into the query
5. Re run and confirm the false positive rate is acceptable
6. Promote to a scheduled analytics rule

Repeat quarterly. New SaaS apps, new VPN endpoints, and new mobile carriers shift the baseline.

---

## Measuring effectiveness

Track these KPIs monthly:

| KPI | Target |
|---|---|
| Mean time to detect (MTTD) AiTM from token replay | Under 5 minutes |
| Mean time to contain (MTTC) confirmed AiTM | Under 1 hour |
| True positive rate per rule | Above 30% for tier 1, above 60% for tier 2 |
| Detection coverage by ATT&CK technique | T1557, T1539, T1078.004, T1098.005, T1114.002 |
| Alert volume per analyst per shift | Below the threshold your team can investigate |

If MTTD is consistently above 1 hour, the queries need tuning or the queries are running too infrequently.
