# Attack Chain: AiTM Token Theft, Phase by Phase

This document walks through every phase of the TokenSnatcher simulation, explains what is happening on the wire, and points to the exact telemetry a defender will see. Use it as a teaching aid when you run the simulation for a new analyst.

---

## Phase 01 — Recon

**What the attacker does**

The operator builds a target list. Public sources are usually enough: LinkedIn for org structure, Crunchbase for executives, the company's own website for technology stack. For Microsoft 365 specifically, tenant existence is trivially confirmed by hitting:

```
https://login.microsoftonline.com/<targetdomain>/.well-known/openid-configuration
```

If the response is 200 OK, the tenant exists and uses Entra ID. The attacker now knows authentication will go through Microsoft.

A lookalike domain is purchased. Common tricks: typo squat (`contoso-corp.com`), service mimicry (`contoso-secure-docs.com`), or homoglyph (`cоntoso.com` with a Cyrillic o).

**Defender visibility**

Almost none. Recon happens off your perimeter. The signal you might catch:

- New domain registration alerts via passive DNS feeds (DomainTools, RiskIQ, urlscan)
- Brand monitoring services flagging lookalike domains
- Public M&A or job posting changes that suggest you are being targeted

**MITRE mapping:** T1589 (Gather Victim Identity Information), T1583.001 (Acquire Infrastructure: Domains)

---

## Phase 02 — Lure

**What the attacker does**

A phishing email is sent. Modern AiTM campaigns no longer use clumsy "your account will be suspended" templates. They use:

- SharePoint share notifications (clone the real template byte for byte)
- DocuSign envelope ready notifications
- HR portal MFA reset requests
- Wire instruction updates from a known vendor (thread hijacking)

The link points to the lookalike domain. The page behind it is a reverse proxy, not a static credential harvester.

**Defender visibility**

- Defender for Office 365 may flag the URL in detonation if the proxy is already known
- Brand new domains get a "newly observed" reputation tag
- Email banners can warn the user the sender is external
- Safe Links rewrites can intercept clicks at delivery time

**The hard truth:** if the domain is freshly registered and the proxy serves Microsoft's actual login page, sandbox verdicts often come back as "suspicious" not "malicious", and the message still lands in the inbox.

**MITRE mapping:** T1566.002 (Spearphishing Link)

---

## Phase 03 — Relay

**What the attacker does**

The victim clicks. They land on the attacker controlled domain. The reverse proxy (Evilginx, Tycoon, EvilProxy, Greatness, Sneaky2FA, whatever flavor) forwards every request and response between the victim's browser and the real `login.microsoftonline.com`.

The victim sees the real Microsoft login page rendered in their browser. The URL bar shows the attacker domain, but most users do not check.

The victim types their username and password. The proxy logs both before forwarding to Microsoft.

**Defender visibility**

A successful Entra ID sign in event is generated, with these key fields:

| Field | Value | Defender note |
|---|---|---|
| `UserPrincipalName` | victim user | Looks normal |
| `IPAddress` | attacker proxy IP | Often a VPS in NL, RU, BG, NG |
| `UserAgent` | victim's real UA | Matches the victim's normal browser |
| `LocationDetails.countryOrRegion` | proxy country | First detection opportunity |
| `RiskEventTypes_V2` | may include `unfamiliarFeatures` | Often LOW or NONE |
| `AppDisplayName` | "Office 365" | Generic |

**This is detection opportunity 1: the sign in IP is foreign to the user's normal pattern.** Identity Protection sometimes catches it as `unfamiliarFeatures`. Often it does not. Pair with a datacenter ASN check for higher fidelity.

**Detections that fire:**
- `aitm-anonymizer-signin.kql`
- `datacenter-asn-signin.kql`

**MITRE mapping:** T1557 (Adversary in the Middle), T1556 (Modify Authentication Process)

---

## Phase 04 — MFA Bypass

**What the attacker does**

Microsoft challenges MFA. The proxy forwards the challenge. The victim's phone buzzes with a real Microsoft Authenticator push or a real SMS or a real number matching prompt.

**The victim approves.** They believe they are logging into Microsoft. They are not wrong. They are logging into Microsoft. The login is just being proxied.

**Defender visibility**

The Entra ID log shows:

```json
{
  "authenticationDetails": [
    {
      "authenticationMethod": "Microsoft Authenticator push notification",
      "succeeded": true,
      "authenticationStepResultDetail": "Authentication completed successfully"
    }
  ],
  "authenticationRequirement": "multiFactorAuthentication",
  "conditionalAccessStatus": "success"
}
```

Everything looks normal because everything is normal. The user really did approve their own MFA prompt.

**This is why AiTM is dangerous.** Push notification MFA, SMS MFA, TOTP, number matching, even most app based MFA fall to AiTM. The only forms that do not are phishing resistant: FIDO2 hardware keys, passkeys, and certificate based authentication. Those bind the credential to the legitimate origin so the proxy cannot complete the handshake.

**MITRE mapping:** T1621 (Multi Factor Authentication Request Generation)

---

## Phase 05 — Token Theft

**What the attacker does**

Microsoft, satisfied with MFA, sets cookies in the proxy response:
- `ESTSAUTHPERSISTENT` (the long lived persistent session cookie, valid up to 90 days)
- `ESTSAUTH` (the short lived session cookie)
- An access token (1 hour)
- A refresh token (up to 90 days)

The proxy harvests all of them into a local database. The victim is redirected to the real `outlook.office.com` and starts their day, none the wiser.

**Defender visibility**

Almost zero. The sign in succeeded normally. No alert fires. The attacker now has a session that is indistinguishable from the legitimate one, except for the IP it will be replayed from.

This is the silent moment. Everything that happens next depends on detecting the replay.

**MITRE mapping:** T1539 (Steal Web Session Cookie), T1528 (Steal Application Access Token)

---

## Phase 06 — Replay

**What the attacker does**

The operator injects the stolen cookies into a headless browser (or even just a curl session with the right headers) on their own infrastructure. They browse to `outlook.office.com`. No MFA prompt. No password prompt. They are signed in.

They start reading mail. They search for keywords: "wire", "invoice", "ACH", "payment", "vendor". They find the threads they want.

**Defender visibility**

This is where you catch them. Multiple high signal events fire:

| Signal | Source | Why it works |
|---|---|---|
| Atypical travel | Entra ID Identity Protection | Same user, two countries, impossible time gap |
| New IP, same session ID | Sign in logs | Sessions do not normally hop IPs |
| New user agent | Sign in logs | Headless Chromium often has telltale UA |
| Risky sign in | Identity Protection ML | Aggregates multiple weak signals |
| MailItemsAccessed burst | UAL | Bulk reading at machine speed |

**Detections that fire:**
- `atypical-travel.kql`
- `session-reuse-new-ip.kql`
- `suspicious-ua.kql`
- `mailitemsaccessed-burst.kql`
- `risky-signin-mailbox-correlation.kql` (this is your highest fidelity rule)

**MITRE mapping:** T1078.004 (Cloud Accounts), T1114.002 (Remote Email Collection)

---

## Phase 07 — Persist

**What the attacker does**

Sessions die. The attacker wants to keep access after the cookie expires. Common persistence methods:

1. **Inbox rules.** Create a rule named `.` or `...` (so the user does not see it in OWA) that moves any email containing "phish", "fraud", "security", or "wire" to RSS Feeds. The attacker can keep using the mailbox without the victim seeing replies.

2. **External forwarding rules.** BCC all outbound mail to an attacker controlled address. Survives session expiry.

3. **OAuth app consent.** Register a malicious Entra ID app, trick the victim (or use the hijacked session) into granting it `Mail.ReadWrite` and `offline_access`. The app's refresh token survives even if the user's session is revoked.

4. **Device registration.** Join a fake device to Entra ID using the stolen token. The new device can be a fallback access path.

**Defender visibility**

Each of these leaves an obvious audit trail:

| Persistence | Audit operation | Detection |
|---|---|---|
| Inbox rule | `New-InboxRule`, `Set-InboxRule` | `new-inbox-rule-hidden.kql` |
| External forwarding | `Set-Mailbox`, `Set-InboxRule` | `external-forwarding.kql` |
| OAuth consent | `Consent to application` | `oauth-unverified-consent.kql` |
| Device registration | `Add device`, `Update device` | Out of scope for this scenario |

**MITRE mapping:** T1098.005 (Email Forwarding Rule), T1564.008 (Hidden Inbox Rule), T1098.001 (Additional Cloud Credentials)

---

## End State

If the defender catches it at Phase 06, the impact is minimal. The attacker read a few emails. Session revoked, password reset, MFA re registered, done.

If the defender catches it at Phase 07, the impact depends on what the attacker did with the access. The most common outcome is business email compromise: the attacker uses the mailbox to send a wire fraud lure to a vendor, intercepts the reply via the hidden inbox rule, and closes a fraudulent payment within 24 to 72 hours.

If the defender does not catch it, median dwell time for an AiTM compromise is 9 days, and median financial impact for a successful BEC linked to AiTM is approximately $120k USD.

---

## What stops this entirely

Detection is necessary but not sufficient. The architectural fix:

1. **Phishing resistant MFA.** FIDO2 keys, passkeys, certificate based auth. The proxy cannot complete the handshake because the credential is bound to the legitimate origin.
2. **Conditional Access with token protection.** Bind tokens to the device or session origin. Microsoft's Token Protection in Conditional Access (preview) directly counters AiTM.
3. **Continuous Access Evaluation (CAE).** Revoke tokens in near real time when risk signals fire.
4. **Block legacy authentication.** Modern token theft assumes modern auth. Disable everything pre OAuth 2.0.
5. **Reduce session lifetime for sensitive apps.** A 1 hour access token with a 24 hour refresh is better than 90 days.

Detection buys you time. Architecture buys you immunity.
