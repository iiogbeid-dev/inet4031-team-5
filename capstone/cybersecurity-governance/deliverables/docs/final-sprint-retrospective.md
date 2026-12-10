# Final Sprint Retrospective

**Sprint:** Final
**Date:** December 10, 2026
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
- We could have improved our communication around tasks that depended on other team members' work.

## Process Change for Next Sprint

If we had another sprint, I think we should schedule a weekly team session to review work, look over blockers, and verify that everyone's contributions work together before merging changes.

## Blockers Encountered and Resolved

- Gitleaks could not execute during the original automated evidence collection. A separate scan was later completed using Gitleaks v8.30.1.
- Two exposed backup credentials were identified in our Git history. We removed the credential assignments from the current tracked file and documented the findings. Credential rotation and backup restoration testing remain pending verification.
- Our team transitioned from the shared VM to Obehi's local VM for the final demonstration. Security verification must be repeated in the new environment.

## Metrics Achieved

- Controls in matrix: 17 (Pass: 12, Fail: 5, Accepted Risk: 0)
- HIGH/CRITICAL image findings before: 132
- HIGH/CRITICAL image findings after: 118 (10.6% reduction)
- Gitleaks unresolved findings: 2 pending credential rotation verification
- `can-i` checks matching prediction: 8 out of 8
- NetworkPolicy block tests passing: 2 out of 2
- Risks in register: 9
- Policies written: 3
- Evidence script run time: 68 seconds
- Evidence script failures/not-run: 5

We ran our evidence collection script again on December 10 using the shared VM. We reduced our HIGH and CRITICAL findings by 14, including the removal of the one CRITICAL finding in the candidate image. All eight RBAC checks and both NetworkPolicy tests passed. The script completed in 68 seconds, although Checkov didn't run and temporary resource cleanup exceeded its timeout. We later confirmed that the temporary resources were removed. These results reflect our shared VM testing, not the local VM rebuild.

## Team Communication During Sprint

Our team divided responsibilities and used GitHub and shared documentation to coordinate our work. Working independently allowed us to make progress on different tasks. More consistent check-ins would have helped us identify problems and technical issues earlier.

## Decisions Made This Sprint

- Classified eight Gitleaks findings as false positives and documented two confirmed credential exposures.
- Automated security evidence collection to make our results repeatable.
- Updated four failing controls to Pass after verifying our RBAC and NetworkPolicy results. We kept the remaining five controls marked as Fail because they still require additional work.

## Team Contributions

| Role | Name | Primary Contribution |
|------|------|----------------------|
| Scrum Master | Megan | Sprint planning, ADR, and project documentation |
| System Admin | Sadiq | Infrastructure and deployment support |
| Developer | Jeculy | Vulnerability scanning and remediation |
| Developer | Ajibola Ogunbanwo | Gitleaks scanning, secrets management, security control matrix, risk register, and evidence documentation |
| QA | Obehi | QA testing, local VM setup, and rebuild demonstration |
