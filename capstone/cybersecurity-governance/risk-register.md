# Risk Register

**Team:** Team 5
**Track:** Cybersecurity and Governance
**Last reviewed:** December 9, 2026
**Governance reviewer:** Ajibola Ogunbanwo

Scores use likelihood × impact, each rated 1 (low) to 5 (high).
Owners are roles from the Harborlight scenario. Accepted risks apply
only to the non-production course exercise and do not constitute
approval for customer or production use.

## Risk Assessment

| ID | Risk | Likelihood | Impact | Score | Owner | Treatment / status |
|---|---|---:|---:|---:|---|---|
| R-01 | HIGH and CRITICAL vulnerabilities may remain in the Flask image following remediation. | 3 | 4 | 12 | Sam Whitfield | Open: Before/after Trivy reports have been collected. Review remaining findings, document exceptions, and verify the remediated image on the rebuilt VM. |
| R-02 | Sample database credentials are embedded in tracked Kubernetes manifest files. | 4 | 5 | 20 | Sam Whitfield | Open: Replace with runtime secret provisioning, rotate credentials before any non-course use, and never store live values in Git. |
| R-03 | MinIO and Restic backup credentials were exposed in Git history and the tracked .gitignore file. Gitleaks identified two confirmed credential exposures and eight false positives. | 4 | 5 | 20 | Elena Brandt | Open: Removed credential assignments from the current .gitignore, verified backup credential file protection, and saved sanitized scan evidence. Credential rotation and backup restoration testing remain outstanding. See evidence/gitleaks/README.md. |
| R-04 | Workload permissions may exceed the Flask application's minimum needs if live RBAC differs from the checked-in role. | 2 | 4 | 8 | Sam Whitfield | Verify: Run all eight recorded kubectl auth can-i checks on the rebuilt VM and remove unnecessary permissions. |
| R-05 | A NetworkPolicy change could unintentionally expose the database or interrupt required application traffic. | 3 | 4 | 12 | Sam Whitfield | Verify: Maintain narrow allow rules and rerun both blocked-path tests, including the authorized Flask-to-database connectivity check. |
| R-06 | Egress is not comprehensively restricted by the current ingress-focused policy set. | 3 | 3 | 9 | Sam Whitfield | Open: Evaluate whether additional egress restrictions are required and document necessary DNS and database traffic before implementing restrictions. |
| R-07 | The application and database depend on a single VM, creating a single point of failure. | 3 | 4 | 12 | Marcus Reyes | Accepted for the non-production course scope only. The final demonstration uses a team member's local VM. Additional infrastructure is outside the project scope. Maintain reproducible deployment and recovery instructions. Reassess before production use. |
| R-08 | Floating image tags can make a rebuild use different upstream content than the original deployment. | 3 | 3 | 9 | Platform Team engineer | Open: Pin reviewed image versions or digests and record the application image tag with each evidence run. |
| R-09 | Evidence can become stale or misleading if copied from the original VM instead of regenerated after rebuild. | 3 | 4 | 12 | Elena Brandt | Open: Generate fresh evidence on the local demonstration VM, record the commit and Kubernetes context, and validate control matrix statuses against the new results. |

## Risk Summary

- Total documented risks: 9
- Open risks: 6
- Risks requiring verification: 2
- Accepted risks: 1
- Highest risk score: 20
- Highest-priority risks: R-02 and R-03

## Accepted Risk Justification

R-07 is accepted because the course environment operates under
infrastructure and budget constraints. A single VM is sufficient
for demonstrating the application's functionality, security controls,
and recovery procedures.

This acceptance does not eliminate the availability risk. A production
deployment would require additional consideration of infrastructure
redundancy, backup recovery, and disaster recovery capabilities.

Marcus Reyes, as CTO, is the designated risk owner and would be
responsible for approving this decision in a real business environment.

## Final Sprint Risk Review

The following activities must be completed or documented as outstanding
before final sign-off:

- Coordinate rotation of the exposed backup credentials.
- Verify backup restoration after credential rotation.
- Review remaining HIGH and CRITICAL image vulnerabilities.
- Verify RBAC and NetworkPolicy controls on the rebuilt VM.
- Generate a fresh timestamped evidence directory.
- Reconcile control matrix statuses with current evidence.
- Document rebuild gaps and any unresolved findings.

Historical evidence remains available for audit traceability but must
not be represented as verification of the rebuilt environment.

## Supporting Evidence

- controls.csv
- evidence/gitleaks/README.md
- evidence/20261120T023920Z/summary.txt
- evidence/20261120T023920Z/trivy-image-before.json
- evidence/20261120T023920Z/trivy-image-after.json
- policies/
- RUNBOOK.md
- REBUILD-GAPS.md

## Review and Approval

Open risks should be reviewed with Elena Brandt and Sam Whitfield
before final acceptance. The accepted single-VM risk is limited to
the course exercise.

Formal business risk approval has not been obtained.

## Revision History

| Date | Contributor | Changes |
|---|---|---|
| December 3, 2026 | Ajibola Ogunbanwo | Updated R-03 following Gitleaks investigation and credential exposure assessment. |
| December 9, 2026 | Ajibola Ogunbanwo | Updated risk descriptions, remediation status, local VM verification requirements, accepted risk justification, and audit evidence references. |
