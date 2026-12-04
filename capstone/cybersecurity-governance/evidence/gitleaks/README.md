# Gitleaks Security Assessment

## Assessment Information
- Author: Ajibola Ogunbanwo
- Date: December 3, 2026
- Tool: Gitleaks 8.30.1
- Scope: Full Git history across all locally available refs

## Scan Results
- Commits scanned: 92
- Data scanned: 10.57 MB
- Scan duration: 2.04 seconds
- Total findings: 10
- Confirmed credential exposures: 2
- False positives: 8

## Confirmed Findings
Two backup credentials were identified in the current
.gitignore file and historical commit dbc3759f:
- MINIO_ROOT_PASSWORD
- RESTIC_PASSWORD

Credential values have been excluded from this report.

## False Positives
Eight findings originated from four Trivy image reports.
These findings matched a public Python GPG signing key
fingerprint rather than private credentials.

## Remediation Completed
- Removed both credential assignments from .gitignore locally.
- Verified that week-8/.env.backup remains ignored.
- Generated a sanitized Gitleaks report.
- Added and verified an exclusion rule for the raw scan report.

## Outstanding Remediation
- Coordinate rotation of the exposed backup credentials.
- Verify backup restoration following credential rotation.
- Review historical credential exposure with the team.
- Merge remediation changes through a pull request.

## Control Status
C-13: Fail

Historical credential exposures remain unresolved.
Credential rotation must be coordinated to preserve
disaster recovery capabilities.

## Business Impact
Exposed backup credentials could compromise backup
confidentiality, integrity, and recovery availability.
Addressing this risk supports Harborlight Logistics'
audit readiness and infrastructure resilience.

## Supporting Evidence
- gitleaks-redacted.json
