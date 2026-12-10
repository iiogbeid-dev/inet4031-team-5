# Final Sprint Retrospective

**Sprint:** Final
**Date:** December 9, 2026
**Scrum Master:** Megan

## Sprint Goals

- Control matrix with at least 15 CIS-style controls, each with a status and an evidence path.
- Saved image and manifest scan reports, with at least one HIGH/CRITICAL finding reduced (before and after).
- Gitleaks report over full Git history with 0 unresolved findings.
- At least 8 `kubectl auth can-i` checks and 2 NetworkPolicy block tests, results matching predictions.
- Risk register with at least 8 scored risks, at least 3 one-page policies, and one script that collects evidence in under 5 minutes.

## What Went Well

- Our team divided the workload for each member's responsibilities, allowing us to work on different parts of the project simultaneously.
- We developed an automated evidence collection script and connected our security controls to specific evidence files.
- We identified security vulnerabilities and credential exposures that were previously undocumented and recorded them in our risk register.

## What Could Improve

- We could have started integrating and testing our individual contributions earlier in the sprint.
- Troubleshooting security tools and transitioning to a local VM took more time than expected.
- We could have improved our communication around tasks that depended on other team members work.

## Process Change for Next Sprint

If we had another sprint, I think we should schedule a weekly team  session to review work, look over blockers, and verify that everyone's contributions work together before merging changes.

## Blockers Encountered and Resolved

- Gitleaks could not execute during the original automated evidence collection. A separate scan was later completed using Gitleaks v8.30.1.
- Two exposed backup credentials were identified in our Git history. We removed the credential assignments from the current tracked file and documented the findings. Credential rotation and backup restoration testing remain pending verification.
- Our team transitioned from the shared VM to Obehi's local VM for the final demonstration. Security verification must be repeated in the new environment.

## Metrics Achieved

- Controls in matrix: 17 (Pass: 8, Fail: 9, Accepted Risk: 0)
- HIGH/CRITICAL image findings before: Pending verification
- HIGH/CRITICAL image findings after: Pending verification
- Gitleaks unresolved findings: 2 pending credential rotation verification
- `can-i` checks matching prediction: Pending verification of 8 checks
- NetworkPolicy block tests passing: Pending verification of 2 tests
- Risks in register: 9
- Policies written: 3
- Evidence script run time: 47 seconds
- Evidence script failures/not-run: 5

These results reflect the available historical evidence and must be verified against the local VM results.

## Team Communication During Sprint

Our team divided responsibilities and used GitHub and shared documentation to coordinate our work. Working independently allowed us to make progress on different tasks. More consistent check-ins would have helped us identify problems and technical issues earlier.

## Decisions Made This Sprint

- Classified eight Gitleaks findings as false positives and documented two confirmed credential exposures.
- Automated security evidence collection to make our results repeatable.
- Preserved failing control statuses until supporting evidence confirms remediation.

## Team Contributions

| Role | Name | Primary Contribution |
|------|------|----------------------|
| Scrum Master | Megan | Sprint planning, ADR, and project documentation |
| System Admin | Sadiq | Infrastructure and deployment support |
| Developer | Jeculy | Vulnerability scanning and remediation |
| Developer | Ajibola Ogunbanwo | Gitleaks scanning, secrets management, security control matrix, risk register, and evidence documentation |
| QA | Obehi | QA testing, local VM setup, and rebuild demonstration |
