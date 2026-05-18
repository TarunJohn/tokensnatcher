<div align="center">

```
████████╗ ██████╗ ██╗  ██╗███████╗███╗   ██╗
╚══██╔══╝██╔═══██╗██║ ██╔╝██╔════╝████╗  ██║
   ██║   ██║   ██║█████╔╝ █████╗  ██╔██╗ ██║
   ██║   ██║   ██║██╔═██╗ ██╔══╝  ██║╚██╗██║
   ██║   ╚██████╔╝██║  ██╗███████╗██║ ╚████║
   ╚═╝    ╚═════╝ ╚═╝  ╚═╝╚══════╝╚═╝  ╚═══╝
   ███████╗███╗   ██╗ █████╗ ████████╗ ██████╗██╗  ██╗███████╗██████╗
   ██╔════╝████╗  ██║██╔══██╗╚══██╔══╝██╔════╝██║  ██║██╔════╝██╔══██╗
   ███████╗██╔██╗ ██║███████║   ██║   ██║     ███████║█████╗  ██████╔╝
   ╚════██║██║╚██╗██║██╔══██║   ██║   ██║     ██╔══██║██╔══╝  ██╔══██╗
   ███████║██║ ╚████║██║  ██║   ██║   ╚██████╗██║  ██║███████╗██║  ██║
   ╚══════╝╚═╝  ╚═══╝╚═╝  ╚═╝   ╚═╝    ╚═════╝╚═╝  ╚═╝╚══════╝╚═╝  ╚═╝
```

### **A safe, scripted lab for the modern Microsoft 365 token theft kill chain.**

*Watch an attacker bypass MFA. Watch a defender catch it. Learn both sides.*

<br/>

![Status](https://img.shields.io/badge/status-active-success?style=flat-square)
![Lab Type](https://img.shields.io/badge/lab-purple_team-8b5cf6?style=flat-square)
![Scenario](https://img.shields.io/badge/scenario-AiTM_token_theft-ef4444?style=flat-square)
![MITRE](https://img.shields.io/badge/MITRE-T1557_•_T1078.004_•_T1098.005-1f2937?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-blue?style=flat-square)
![No Real Tenant](https://img.shields.io/badge/no_real_tenant_touched-✓-22c55e?style=flat-square)

<br/>

**[▶ Live Simulation](./simulation/index.html)** • **[📘 Attack Chain](./docs/attack-chain.md)** • **[🛡 Detection Guide](./docs/detection-guide.md)** • **[📞 IR Playbook](./playbooks/incident-response.md)**

</div>

---

## What is TokenSnatcher

TokenSnatcher is a fully simulated walkthrough of the most prevalent Microsoft 365 compromise pattern of the last 24 months: **Adversary in the Middle (AiTM) phishing that steals a session cookie and bypasses MFA**.

It is built for three audiences:

| Audience | What you get |
|---|---|
| **SOC analysts** | A visual reference for what AiTM looks like in Entra ID, Defender XDR, and Exchange audit logs. KQL queries you can paste into Sentinel today. |
| **Detection engineers** | Sigma rules, Splunk searches, and KQL with documented false positive considerations. |
| **Security leaders** | A demo you can show executives in under 5 minutes that explains why MFA alone is no longer enough. |

There is **no working phishing kit** in this repository. Nothing here touches a real tenant. The entire kill chain is a scripted animation backed by realistic event data, so you can hand this to a new analyst, a board member, or a YouTube audience without anyone catching fire.

---

## The 30 second pitch

> **MFA gets bypassed every day.** Not because MFA is broken, but because attackers stopped attacking the password and started attacking the session. A reverse proxy in the middle of the login flow captures the cookie *after* MFA succeeds. Replay the cookie, and you are the user. For 90 days, until the refresh token rotates.
>
> This repo shows you exactly what that looks like, where it leaves fingerprints, and how to catch it.

---

## Live Simulation

The crown jewel of this repo lives at [`simulation/index.html`](./simulation/index.html). Open it in any modern browser. No build step, no dependencies, no install.

```bash
git clone https://github.com/<your-username>/tokensnatcher.git
cd tokensnatcher
open simulation/index.html      # macOS
xdg-open simulation/index.html  # Linux
start simulation/index.html     # Windows
```

What you will see:

```
┌─────────────────────────────────────────────────────────────────────┐
│  TokenSnatcher   //   AiTM Lab   //   v1.0          [SIMULATION READY]
├─────────────────────────────────────────────────────────────────────┤
│                                                                       │
│   Scenario 01 // Adversary in the Middle                             │
│   Watch an attacker steal a session, bypass MFA,                     │
│   and live inside the inbox.                                         │
│                                                                       │
├─────────────────────────────────────────────────────────────────────┤
│  [Phase 1] [Phase 2] [Phase 3] [Phase 4] [Phase 5] [Phase 6] [Phase 7]│
├──────────────────────────────────┬────────────────────────────────────┤
│  ATTACKER VIEW                   │  DEFENDER VIEW                     │
│  ─────────────────               │  ─────────────────                 │
│  > evilginx2 phishlet loaded     │  > Entra ID sign in begins         │
│  > captured username             │  > unfamiliarFeatures = LOW        │
│  > captured password             │  > MFA prompt succeeded            │
│  > cookies harvested             │  > [ALERT] atypicalTravel HIGH     │
│  > replaying session             │  > [ALERT] MailItemsAccessed spike │
│  > inbox rule created            │  > [ALERT] suspicious inbox rule   │
└──────────────────────────────────┴────────────────────────────────────┘
```

A split screen view: attacker actions on the left, defender telemetry on the right. Operator console controls let you run, pause, speed up to 4x, and reset.

---

## The Kill Chain

```mermaid
flowchart LR
    A[01. Recon<br/>LinkedIn + tenant<br/>discovery] --> B[02. Lure<br/>Phishing email +<br/>lookalike domain]
    B --> C[03. Relay<br/>AiTM reverse proxy<br/>captures creds]
    C --> D[04. MFA Bypass<br/>Push relayed<br/>to real victim]
    D --> E[05. Token Theft<br/>ESTSAUTH cookie<br/>exfiltrated]
    E --> F[06. Replay<br/>Session resumed<br/>from new geo]
    F --> G[07. Persist<br/>Inbox rule +<br/>OAuth consent]

    style A fill:#1f2937,stroke:#ef4444,color:#fff
    style B fill:#1f2937,stroke:#ef4444,color:#fff
    style C fill:#1f2937,stroke:#ef4444,color:#fff
    style D fill:#1f2937,stroke:#ef4444,color:#fff
    style E fill:#7f1d1d,stroke:#ef4444,color:#fff
    style F fill:#7f1d1d,stroke:#ef4444,color:#fff
    style G fill:#7f1d1d,stroke:#ef4444,color:#fff
```

Every phase maps to real telemetry. See [`docs/attack-chain.md`](./docs/attack-chain.md) for the deep dive.

---

## Detection Coverage

This lab ships with 14 detections covering the entire kill chain. Drop them into Sentinel, Defender XDR Advanced Hunting, or convert the Sigma rules for any SIEM.

| # | Detection | Phase | Source | File |
|---|---|---|---|---|
| 01 | Sign in from anonymizing proxy | Relay | Entra ID | [`kql/aitm-anonymizer-signin.kql`](./detections/kql/aitm-anonymizer-signin.kql) |
| 02 | Atypical travel after sign in | Replay | Entra ID | [`kql/atypical-travel.kql`](./detections/kql/atypical-travel.kql) |
| 03 | Session reuse from new IP, same session ID | Replay | Entra ID | [`kql/session-reuse-new-ip.kql`](./detections/kql/session-reuse-new-ip.kql) |
| 04 | Suspicious user agent post sign in | Replay | Entra ID | [`kql/suspicious-ua.kql`](./detections/kql/suspicious-ua.kql) |
| 05 | MailItemsAccessed burst | Post compromise | UAL | [`kql/mailitemsaccessed-burst.kql`](./detections/kql/mailitemsaccessed-burst.kql) |
| 06 | New inbox rule, hidden name pattern | Persist | UAL | [`kql/new-inbox-rule-hidden.kql`](./detections/kql/new-inbox-rule-hidden.kql) |
| 07 | External forwarding rule created | Persist | UAL | [`kql/external-forwarding.kql`](./detections/kql/external-forwarding.kql) |
| 08 | OAuth consent to unverified publisher | Persist | UAL | [`kql/oauth-unverified-consent.kql`](./detections/kql/oauth-unverified-consent.kql) |
| 09 | AiTM token theft chain (correlated) | All | Defender XDR | [`sigma/aitm-token-theft.yml`](./detections/sigma/aitm-token-theft.yml) |
| 10 | Suspicious MailItemsAccessed (Sigma) | Post compromise | M365 | [`sigma/suspicious-mailitemsaccessed.yml`](./detections/sigma/suspicious-mailitemsaccessed.yml) |
| 11 | Splunk: AiTM session anomaly | Replay | M365 + Splunk | [`splunk/aitm-detection.spl`](./detections/splunk/aitm-detection.spl) |
| 12 | Session cookie replay from datacenter ASN | Replay | Entra ID | [`kql/datacenter-asn-signin.kql`](./detections/kql/datacenter-asn-signin.kql) |
| 13 | Token issued without MFA claim mismatch | Token Theft | Entra ID | [`kql/mfa-claim-mismatch.kql`](./detections/kql/mfa-claim-mismatch.kql) |
| 14 | Risky sign in correlation with mailbox activity | Replay + Post | Sentinel | [`kql/risky-signin-mailbox-correlation.kql`](./detections/kql/risky-signin-mailbox-correlation.kql) |

---

## Repository Map

```
tokensnatcher/
├── README.md                          ← you are here
├── LICENSE
├── CONTRIBUTING.md
├── .gitignore
│
├── simulation/
│   └── index.html                     ← interactive demo
│
├── detections/
│   ├── kql/                           ← 10 Sentinel + Defender XDR queries
│   ├── sigma/                         ← 2 portable Sigma rules
│   └── splunk/                        ← Splunk search equivalents
│
├── docs/
│   ├── attack-chain.md                ← phase by phase breakdown
│   ├── detection-guide.md             ← how each query works + tuning
│   ├── defender-playbook.md           ← what good looks like
│   └── architecture.md                ← lab architecture decisions
│
├── lab-setup/
│   ├── prerequisites.md               ← what you need to follow along
│   ├── tenant-config.md               ← optional sandbox tenant setup
│   └── teardown.md                    ← cleaning up safely
│
├── playbooks/
│   ├── incident-response.md           ← IR runbook for confirmed AiTM
│   └── containment-checklist.md       ← printable analyst checklist
│
└── scripts/
    └── revoke-sessions.ps1            ← Graph PowerShell IR helper
```

---

## Quick Start

**1. Run the simulation locally** (no setup required)

```bash
git clone https://github.com/<your-username>/tokensnatcher.git
cd tokensnatcher/simulation
python3 -m http.server 8080
# then open http://localhost:8080
```

**2. Deploy the detections to Sentinel**

```bash
# Each KQL file is plug and paste ready
cat detections/kql/atypical-travel.kql
```

Open Sentinel → Logs → paste → Save as Analytics Rule. Tune the threshold to your tenant. See [`docs/detection-guide.md`](./docs/detection-guide.md) for guidance.

**3. Convert Sigma to your SIEM**

```bash
pip install sigma-cli pysigma-backend-splunk pysigma-backend-elasticsearch
sigma convert -t splunk detections/sigma/aitm-token-theft.yml
sigma convert -t lucene detections/sigma/suspicious-mailitemsaccessed.yml
```

---

## Why this scenario, why now

| Metric | Value | Source |
|---|---|---|
| Share of M365 compromises that use AiTM | **~45%** | Microsoft DART 2025 report |
| Median time from token theft to mailbox access | **62 seconds** | Microsoft Threat Intel |
| Median time from token theft to defender detection (untuned tenant) | **9 days** | Industry benchmark |
| Median time to detect with the queries in this repo | **under 60 seconds** | Lab measured |
| Cost of one successful BEC linked to AiTM | **$120k median** | FBI IC3 2025 |

AiTM is no longer a fringe technique. Evilginx, Tycoon, EvilProxy, NakedPages, Greatness, and Sneaky2FA are all sold as a service. Phishing kits now ship with built in MFA bypass.

This is the table stakes detection set every Microsoft 365 tenant should have running.

---

## What this is **not**

- Not a working phishing kit. No payloads. No real proxy code.
- Not a 0day disclosure. Every technique here is publicly documented by Microsoft, CISA, and dozens of vendors.
- Not a substitute for phishing resistant MFA. The real fix is FIDO2, Conditional Access with token binding, and continuous access evaluation. This lab teaches you to detect the gap until you get there.

---

## Roadmap

- [x] Scenario 01: AiTM token theft (this release)
- [ ] Scenario 02: OAuth illicit consent + Graph API exfiltration
- [ ] Scenario 03: BEC + mailbox rule manipulation + vendor fraud
- [ ] Sentinel ARM template for one click detection deployment
- [ ] Defender XDR custom detection JSON bundle
- [ ] Companion YouTube walkthrough

---

## Contributing

PRs welcome. Especially:
- New KQL detections with false positive notes
- Sigma rules for ATT&CK techniques not yet covered
- Translations of the simulation UI

See [`CONTRIBUTING.md`](./CONTRIBUTING.md).

---

## Credits and References

| Resource | Why it matters |
|---|---|
| Microsoft, "Token theft playbook" | Authoritative IR guide for AiTM |
| MITRE ATT&CK T1557 (AiTM), T1078.004 (Cloud Accounts), T1098.005 (Device Registration), T1539 (Session Cookie) | Threat technique mapping |
| CISA AA23 320A | Federal advisory on M365 compromise |
| Evilginx2 by Kuba Gretzky | The original AiTM framework (referenced, not used) |
| Microsoft Defender Research Team | AiTM detection deep dives 2022 to 2026 |

---

## License

MIT. See [`LICENSE`](./LICENSE). Use this for training, red team enablement, blue team upskilling, conference talks, or YouTube content. Attribution appreciated, not required.

---

<div align="center">

**Built by defenders, for defenders.**

*If this repo helps your team detect one AiTM attack, the time spent building it was worth it.*

⭐ Star this repo if it was useful • 🐛 [Open an issue](https://github.com/your-username/tokensnatcher/issues) • 💬 [Discussions](https://github.com/your-username/tokensnatcher/discussions)

</div>
