# Contributing to TokenSnatcher

Thanks for wanting to make this better. AiTM defense is a moving target and the community wins when defenders share what they learn.

---

## What we want

**New detections.** If you have written a KQL query, Sigma rule, or Splunk search that catches AiTM or M365 token theft from a new angle, ship it. Open a PR adding the query under `detections/` with the same header format as the existing files (purpose, MITRE mapping, phase, false positive notes).

**Better tuning notes.** Every detection has a false positive shape. If you have run a query against a real tenant and discovered legitimate scenarios that trip it, update the tuning section in `docs/detection-guide.md` with what you learned.

**Additional scenarios.** Scenario 02 (OAuth illicit consent) and Scenario 03 (BEC with mailbox rule manipulation) are on the roadmap. If you want to build one, open an issue to discuss the structure before doing the work.

**Simulation improvements.** Better animations, accessibility, mobile responsiveness, translations of the UI strings, alternative aesthetic themes. The simulation should remain a single self contained HTML file with no build step.

**Documentation polish.** Typos, clearer explanations, better diagrams, examples that worked for your team.

**Sentinel / Defender XDR deployment artifacts.** ARM templates, Bicep, JSON detection rule exports. These would make the queries deployable in one click.

---

## What we will not accept

**Working offensive code.** No phishing kits, no reverse proxy implementations, no credential harvesters, no token relayers. If you contribute something that could be used to attack a tenant, the PR will be closed without comment.

**Detection content tuned to a specific organization.** Keep allowlists empty in the published queries. Document where allowlists belong rather than baking yours in.

**Sensitive examples.** No real victim domains, no real attacker infrastructure that is still active, no leaked credentials, no IOCs from your own incidents that have not been published elsewhere first.

---

## How to contribute

1. Fork the repo
2. Create a feature branch: `git checkout -b feature/new-detection-name`
3. Make your changes
4. Test what you can test. For detection queries, paste them into your own Sentinel or XDR workspace and confirm they parse and return results when fed test data.
5. Update relevant documentation
6. Commit with a clear message
7. Push and open a PR

PRs should include:
- A clear description of what changed
- The reason for the change (what gap does this close)
- Any breaking changes called out
- Updates to README detection coverage table if you added a detection

---

## Style notes

- Prose: avoid hyphens where natural language permits. Compound modifiers are usually clearer without them.
- KQL: comment every non obvious join or extend. Include MITRE mapping in the header.
- Sigma: follow the standard schema. Validate with `sigma check` before submitting.
- File names: lowercase with hyphens, e.g. `new-detection-name.kql`.

---

## Code of conduct

Be helpful. Be specific. If you disagree with an approach, propose an alternative rather than just rejecting the existing one. Defenders do not have time for adversarial reviewers.

If you find yourself drafting a comment that would feel bad to receive, rewrite it.

---

## Recognition

Contributors are credited in the commit history. For substantial contributions (new scenarios, major detection sets, complete documentation rewrites), open an issue and we will add you to a CONTRIBUTORS file. Anonymity is fine; ghost commits via a generic handle are welcome.

---

## Questions

Open a discussion under the Discussions tab. For sensitive issues (potential abuse of the repo, vulnerabilities in lab tooling, takedown requests), email the maintainer directly.
