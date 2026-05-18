# Architecture

How TokenSnatcher is built, why we made the choices we made, and where the lab fits in your existing tooling.

---

## Design principles

**1. No working offensive code**

This repo simulates an attack visually. It does not include a functional phishing kit, reverse proxy, or token harvester. The point is education and detection, not enablement. If you need a real AiTM kit for authorized red team work, use the open source projects that already exist (Evilginx, modlishka). Those projects are responsible for their own usage policies. TokenSnatcher is not a substitute.

**2. Zero install for the demo**

The simulation runs in a single HTML file with no build step, no npm install, no Docker, no Python virtualenv. Open it in a browser. Done. This matters because the most common use cases are SOC training and executive demos, both of which fail if the demo requires setup.

**3. Detection content is platform agnostic where possible**

KQL is Microsoft native. Sigma is portable. Splunk is included as the most common alternative. The documentation explains how to translate to Elastic, Chronicle, and others.

**4. Defender first framing**

Every section ends with detection guidance. Every attack phase points to telemetry. This is a blue team resource that happens to explain red team technique, not the other way around.

---

## Repository structure rationale

```
tokensnatcher/
├── simulation/         ← the showcase. Demo this in YouTube videos, conf talks, board decks.
├── detections/         ← the operational value. Drop these into your SIEM.
├── docs/               ← the why. Read these before deploying detections.
├── playbooks/          ← the response. Print these and put them on the wall.
├── lab-setup/          ← optional for those who want a real sandbox tenant.
└── scripts/            ← IR helper scripts. Tested but use at your own risk.
```

The split mirrors how a defender actually uses the content. The simulation teaches. The detections operate. The playbooks respond.

---

## Simulation architecture

The HTML simulation is a self contained single page application written in vanilla JavaScript. No frameworks, no build step.

**Why no React or Vue:** the goal is portability. A single HTML file that anyone can open, host on any web server, or embed in a presentation. Frameworks add complexity that buys nothing here.

**Why no real attack code:** because a working phishing kit in a public repo is a liability. We simulate the timing, the events, the telemetry, and the visual story. Defenders who understand the simulation can recognize the real thing.

**The 7 phases are a state machine:**

```
[Recon] → [Lure] → [Relay] → [MFA Bypass] → [Token Theft] → [Replay] → [Persist]
```

Each phase has a scripted attacker log and a scripted defender log, both shown live with appropriate timing offsets. The defender side mirrors the actual fields and tag patterns you would see in Entra ID and UAL.

**Stat counters are dynamic:**
- Events generated (incremented per log line on either side)
- IoCs surfaced (URLs, IPs, user agents)
- Detections fired (red flag count for the defender)
- Time to detect (calculated from first replay event to first defender alert)

The MTTD counter is the most important number on screen. It demonstrates that with good detections, the defender wins by about 4 minutes against an attacker that has weeks of dwell time in an unprotected tenant.

---

## Detection architecture

### Coverage matrix

The 14 detections map across the kill chain:

```
                  Recon   Lure   Relay   MFA   Token   Replay   Persist
01 Anonymizer                      X
02 Atypical travel                                       X
03 Session reuse                                         X
04 Suspicious UA                                         X
05 Mail burst                                                       X
06 Hidden inbox rule                                                X
07 External forward                                                 X
08 OAuth consent                                                    X
09 Sigma chain      (correlates 02 + 06 + 14)
10 Sigma mailburst  (Sigma version of 05)
11 Splunk chain     (correlates 02 + 06)
12 Datacenter ASN                  X                     X
13 MFA claim                                X
14 Risky + mailbox                                       X         X
```

Every phase from Relay onward has at least 3 independent detections. This is intentional. Single signal AiTM detection is not reliable enough. Correlation across multiple weak signals is.

### Detection tier classification

| Tier | Description | Examples |
|---|---|---|
| **Tier 1: high fidelity** | Low false positive rate, automated containment safe | 03, 06, 07, 14 |
| **Tier 2: medium fidelity** | Worth investigating, needs human review | 01, 02, 04, 05, 12 |
| **Tier 3: contextual** | Useful for hunting and chaining, noisy on its own | 08, 13 |

Automate response (token revocation, user disable) only on Tier 1. Tier 2 generates incidents. Tier 3 enriches hunts.

---

## Data sources required

| Source | Where it lives | What it gives you |
|---|---|---|
| Entra ID Sign In Logs | `SigninLogs` table in Sentinel | Sign in events, IP, UA, risk signals |
| Entra ID Non Interactive Sign In Logs | `AADNonInteractiveUserSignInLogs` | Token redemption events |
| Entra ID Audit Logs | `AuditLogs` | App consent, role changes |
| Unified Audit Log (Exchange) | `OfficeActivity` | Mailbox access, inbox rules, forwarding |
| Identity Protection | `AADRiskyUsers`, `AADUserRiskEvents` | ML risk signals |

Without sign in log ingestion you have no detection. Make sure your diagnostic settings forward sign in logs and audit logs to your SIEM. The Microsoft documentation walks through it.

---

## How this scales beyond Scenario 01

The repo is built so additional scenarios can be added as parallel modules:

```
tokensnatcher/
├── simulation/
│   ├── index.html          ← Scenario 01 (this release)
│   ├── scenario-02.html    ← OAuth consent + Graph exfil (future)
│   └── scenario-03.html    ← BEC + mailbox rule manipulation (future)
├── detections/
│   ├── scenario-01/        ← grouped by scenario
│   ├── scenario-02/
│   └── scenario-03/
└── docs/
    ├── scenario-01/
    ├── scenario-02/
    └── scenario-03/
```

The simulation engine is generic. Plug in a new phase array and detection set, and a new scenario renders. The roadmap section in the main README lists what is queued.

---

## Why not include a real lab tenant?

Some labs ship Terraform to deploy a sandbox Entra ID tenant. We considered this and chose not to.

**Reasons:**

1. Microsoft 365 trial tenants expire and require credit cards
2. Customizing a tenant for AiTM realism (sample users, sample mail, baseline activity) is fragile and breaks frequently
3. The simulation accomplishes 90% of the training value at 0% of the setup cost
4. Defenders learning the queries can run them against their production tenant immediately. The simulation teaches the pattern. Production teaches the false positive shape.

For those who do want a real sandbox tenant, `lab-setup/tenant-config.md` documents an optional minimal configuration. It is not required.

---

## Security and ethics

This repo:

- Does not contain working offensive tooling
- Does not target real organizations
- Does not include real victim data
- Uses fictional examples (contoso.com, jdoe@contoso.com) throughout

The detection content is the same content that Microsoft, CISA, the SANS Institute, and dozens of vendors publish openly. We are not disclosing techniques. We are organizing the existing public knowledge into a usable training package.

If you find a way this repo could be abused that we have not anticipated, open an issue.
