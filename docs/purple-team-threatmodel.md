# Purple-team threat model & methodology (Red-lead)

Companion to [red-team-handoff.md](red-team-handoff.md). The tabletop apps
(`red-team`, `purple-team`) are the *consented, fictional* instrument; this
document is the threat model they abstract from, and the methodology the
engagement interfaces to.

## Scope statement (governing sentence)

> Adversaries recognize no rules of engagement; emulation exists to model that
> rulelessness **safely** — including attacks on the defenders themselves as the
> attack surface — while remaining legally and ethically contained.

Rulelessness is a property of the **adversary plane**, not the **engagement
plane**. An authorized operation has scope and RoE as structural necessities
(legal liability, safety, telemetry integrity), not as politeness. Any claim
that red teams themselves operate rulelessly is false and will be rejected by
reviewers with operational experience.

## Thesis

Adversaries already run a ruthless, **nonconsensual purple loop** against
defenders — probing responses, isolating what got caught, iterating to a clean
repeatable path. The defense's counter-loop is slower, consensual, and usually
**broken at the interface** between red findings and blue detection/response.
The vulnerability is the interface, not the tooling. (Categories C + E below.)

## Categories

Each category notes how the **consented tabletop** models it, or why it is
**documented-only** (threat reality, excluded from any sanctioned engagement).
ATT&CK IDs are given only where a real technique maps cleanly; several items are
*behavioral patterns* with no 1:1 technique — verify IDs against current ATT&CK.

### A. Attacks on the SOC's attention economics
Analyst attention is the scarcest blue resource and the primary target.
- Signal burial under volumetric noise (cf. T1498 network DoS as the noise source).
- Normalcy anchoring — conditioning a signature class to "known noise," then acting through the blind spot.
- Threshold-calibration probing — operating permanently just below escalation triggers.
- Rhythm exploitation — shift handoffs, weekends/holidays, patch Tuesday, live-incident overload.
- Slow-burn ("boiling frog") persistence — spacing actions so no aggregate pattern forms in working memory.

*Tabletop:* modeled abstractly as pressure moves and a **fatigue tally** against a
fictional boundary — the existing `red-team` drill. No real SOC, no real noise.

### B. Feints, anti-forensics, counter-deception
- Sacrificial/decoy paths fixing attention while the real path stays quiet.
- False-flag attribution to misdirect IR playbook selection (cf. T1036 Masquerading).
- Evidence-layer attacks — timestomp (T1070.006), selective log deletion (T1070), forwarder/pipeline poisoning. *Target the record, not the event.*
- Monitoring-plane compromise — blinding EDR, exclusion rules, sensor tamper, SIEM as target+listening post (T1562 Impair Defenses; .001 disable/modify tools, .006 indicator blocking).
- Deception inversion — detecting and feeding blue's honeytokens curated false signal.
- Parallel-path forcing — multiple chains to force triage; the ignored path wins.

*Tabletop:* usable as **scenario cards** (decoy vs. real, attribution misdirection)
— abstract decisions, never live log tampering.

### C. Response-capability mapping (the meta-attack)
- Playbook probing — cheap triggered detections to time/observe containment order, staffing dips, auto-vs-manual isolation.
- Feedback-evasion loops — alter one variable per partial detection until a clean path exists (the adversary's nonconsensual purple loop).

*Tabletop:* the richest **debrief** material — model blue's response as the thing
under test. Core of the thesis.

### D. Human-targeting of the defense org
- Process-jacking (helpdesk resets, service-desk impersonation, fake change/audit tickets) — attack trusted *processes*, not people.
- Authority spoofing within security itself (impersonating red team/auditor/vendor: "ignore the alerts") — cf. T1656 Impersonation.
- MFA fatigue / prompt bombing — T1621.
- Event piggybacking — timing lures to real anchors (breach news, M365 migration, payroll day).
- Trust-transfer chains — compromise one trusted channel so later lures arrive pre-validated.
- **Demoralization ops** (taunts, defacement, insider-suspicion seeding to fracture internal trust): **DOCUMENTED-ONLY.** Pure adversary behavior with no legitimate emulation equivalent. Never an app feature, never an engagement action. Recorded here solely to explain why RoE excludes it.

*Tabletop:* only the abstract social principles (authority, urgency, familiarity)
appear, against fictional desks. Real-person targeting/contact/profiling and the
demoralization set are excluded by the same guardrail as the rest of the project.

### E. The purple interface (remediation side — the constructive half)
This is where "poor interfacing" becomes concrete and fixable.
- **Control/white cell** — trusted intermediary holding live-op knowledge, handling deconfliction ("is this us or a real incident?"), enforcing stop conditions.
- **Streaming ground truth** — push C2 logs/commands/timestamps to blue live, so blue hunts reality instead of reconstructing it.
- **Detection coverage matrix** — ATT&CK Navigator layers: attempted → detected → alerted → responded. Gaps become geometric, not anecdotal.
- **Close-the-loop validation** — blue tunes a detection, red replays the exact technique; the loop closes only on a *confirmed* detection.
- **Response metrics under load** — MTTD/MTTR per technique measured during realistic chaos, because "detect it in a quiet room" ≠ "detect it during an outage."
- **Failure taxonomy** (the interface-defect framing):
  - *Detection failure* — silent start blue never noticed.
  - *Ingestion failure* — finding died in a report.
  - *Process failure* — detected but unresponded.
  - *Capability failure* — responded but ineffective.

*Tabletop:* the `purple-team` debrief + the shared report are the seed of this —
the report *is* the red↔blue interface. The failure taxonomy should become the
debrief's outcome vocabulary.

## Honesty boundaries

- No unpublished tradecraft is invented here. Where real adversaries exceed
  public knowledge (certain nation-state tradecraft, brokered 0-day operations),
  the paper should mark that as the documented frontier rather than speculate.
- This document models behavior for defense and authorized emulation. It is not
  an operational playbook: the tabletop apps stay fictional, consented and
  offline, and category D's demoralization set is excluded from both the apps
  and any engagement.
