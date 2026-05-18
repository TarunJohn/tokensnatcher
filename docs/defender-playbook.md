# Defender Playbook: What Good Looks Like Against AiTM

A capability maturity model for AiTM defense. Use this to score your tenant and prioritize the next investment.

---

## Maturity ladder

| Level | Posture | Likely outcome against AiTM |
|---|---|---|
| **Level 0 — Exposed** | MFA enabled, but push notification only. No CA policies. Standard sign in logs only. | Compromise undetected for 7 to 30 days. |
| **Level 1 — Aware** | Identity Protection enabled. Risky sign in alerts reviewed by tier 1. | Detection within 24 hours. Likely some mailbox access by then. |
| **Level 2 — Detecting** | Custom KQL detections running (this repo). MailItemsAccessed enabled. SOC playbook exists. | Detection within minutes. Containment within 1 hour. |
| **Level 3 — Resistant** | Phishing resistant MFA for sensitive roles. Token protection in CA. Continuous Access Evaluation. | AiTM proxy fails handshake. No token issued. Attack stops at Phase 3. |
| **Level 4 — Immune** | Passkeys or FIDO2 keys enforced tenant wide. Device based CA. Token binding everywhere. | AiTM is not a viable technique against this tenant. |

Most enterprises sit at Level 1. The goal of this repo is to move you to Level 2. The strategic goal is Level 3 or 4.

---

## Pre incident: what to have in place

**Identity controls**

- [ ] Conditional Access policy blocking legacy authentication tenant wide
- [ ] Conditional Access policy requiring MFA for all users
- [ ] Identity Protection enabled with user risk and sign in risk policies
- [ ] Authentication strength: FIDO2 or Authenticator with number matching for privileged users
- [ ] Block external auto forwarding via Exchange Online outbound spam policy
- [ ] App consent restricted to verified publishers for low risk scopes
- [ ] Admin consent workflow enabled for high risk scopes

**Logging and visibility**

- [ ] Microsoft 365 E5 or G5 licensing for at least admin and high risk users (gets you MailItemsAccessed)
- [ ] Unified Audit Log retention: minimum 90 days, 1 year preferred
- [ ] Entra ID sign in logs piped to Sentinel or SIEM
- [ ] Office 365 management activity API consumed by SIEM
- [ ] Defender XDR alert connector enabled in Sentinel

**Detection coverage**

- [ ] All 14 detections from this repo deployed and tuned
- [ ] Detection 14 (correlated risky sign in + mailbox activity) on critical alert priority
- [ ] Automation playbook to revoke session and disable user on critical alert

**Response readiness**

- [ ] Documented IR runbook for AiTM (see `playbooks/incident-response.md`)
- [ ] Containment checklist in analyst portal (see `playbooks/containment-checklist.md`)
- [ ] Graph PowerShell module pre installed on IR jump host
- [ ] Pre approved revoke session scripts (see `scripts/revoke-sessions.ps1`)
- [ ] Communication template for affected user
- [ ] Communication template for executive notification

**User awareness**

- [ ] Quarterly phishing simulations including AiTM scenarios
- [ ] User training on URL inspection and MFA push fatigue
- [ ] Clear reporting channel for suspicious emails (Report Phishing button)

---

## During an incident: posture by phase

### If detected during Phase 03 to 05 (Relay through Token Theft)

You caught it before any data accessed. Excellent.

1. Disable the user account immediately
2. Revoke all refresh tokens via Graph (`Revoke-MgUserSignInSession`)
3. Force password reset
4. Re register MFA from a known good device
5. Block the attacker IP at perimeter
6. Submit URL to Microsoft as phishing
7. Hunt for other users who received the same email

### If detected during Phase 06 (Replay)

The attacker has accessed mail. Assess scope before declaring done.

1. All of the above
2. Run `MailItemsAccessed` query for the user to enumerate every item touched
3. Run sent items query to confirm no outbound mail from the attacker
4. Check for inbox rules created during the window
5. Check for OAuth consents granted during the window
6. Determine if any sensitive data was read (financial, PII, IP)
7. If sensitive, engage legal and consider notification obligations

### If detected during Phase 07 (Persist)

Attacker has established persistence. This is now a full incident.

1. All of the above
2. Enumerate and delete all inbox rules created in last 7 days
3. Enumerate and remove all OAuth grants made in last 7 days
4. Check for device registrations made in last 7 days
5. Audit sent items for the entire mailbox for evidence of BEC outbound
6. If outbound BEC detected, contact recipients to warn of fraud
7. Engage finance to monitor for fraudulent wire requests
8. Threat hunt across other accounts for the same attacker infrastructure (IP, ASN, user agent)

---

## Post incident: lessons learned checklist

After every AiTM incident, run this review:

- What signal first caught it?
- How many other signals fired but were not triaged?
- What was the time between first signal and analyst action?
- What was the time between analyst action and containment?
- Did the user report the email? If not, why not?
- Was the user already trained on AiTM specifically?
- Were any detections noisy enough that the real alert was buried?
- What architectural control would have prevented this entirely?

Track these monthly. Patterns reveal where the next investment goes.

---

## The strategic posture

Detection is necessary. Detection is not sufficient.

The architectural truth: as long as your tenant accepts username plus password plus push MFA, AiTM remains viable. Phishing resistant MFA changes the equation. The attacker proxy cannot complete the cryptographic handshake because the credential is bound to the legitimate origin.

Path to Level 3:

1. Roll out FIDO2 keys or passkeys to privileged users first (admins, finance, legal, executive assistants)
2. Enable Conditional Access policy requiring authentication strength "phishing resistant" for those users
3. Expand to all users with high data access (HR, M&A, IP holders)
4. Long term: enable for the whole tenant

Path to Level 4:

1. Replace passwords entirely with passkeys
2. Enable Token Protection in Conditional Access tenant wide
3. Enable Continuous Access Evaluation for all supported workloads
4. Block legacy authentication permanently
5. Require compliant device for all sensitive app access

Most organizations take 12 to 24 months to move from Level 1 to Level 3. The detections in this repo are how you survive in the meantime.
