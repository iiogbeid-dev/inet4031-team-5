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
| R-01 | HIGH and CRITICAL vulnerabilities may remain in the Flask image following remediation. | 3 | 4 | 12 | Sam Whitfield | Open residual risk: The supplied before/after lists show 62 to 53 HIGH package-CVE entries and 19 to 15 distinct CVE IDs. Debian's tracker lists the 13 remaining no-FixedVersion CVEs as vulnerable in the installed Trixie package versions; fixes are in newer releases for some, while Debian marks others no-dsa or postponed. Two additional remaining CVEs have fixed PyPI versions. Track the release-specific status and remediation under C-05 below; confirm against the actual scan reports. |
| R-02 | Sample database credentials are embedded in tracked Kubernetes manifest files. | 4 | 5 | 20 | Sam Whitfield | Open: Replace with runtime secret provisioning, rotate credentials before any non-course use, and never store live values in Git. |
| R-03 | MinIO and Restic backup credentials were exposed in Git history and the tracked .gitignore file. Gitleaks identified two confirmed credential exposures and eight false positives. | 4 | 5 | 20 | Elena Brandt | Open: Removed credential assignments from the current .gitignore, verified backup credential file protection, and saved sanitized scan evidence. Credential rotation and backup restoration testing remain outstanding. See evidence/gitleaks/README.md. |
| R-04 | Workload permissions may exceed the Flask application's minimum needs if live RBAC differs from the checked-in role. | 2 | 4 | 8 | Sam Whitfield | Verify: Run all eight recorded kubectl auth can-i checks on the rebuilt VM and remove unnecessary permissions. |
| R-05 | A NetworkPolicy change could unintentionally expose the database or interrupt required application traffic. | 3 | 4 | 12 | Sam Whitfield | Verify: Maintain narrow allow rules and rerun both blocked-path tests, including the authorized Flask-to-database connectivity check. |
| R-06 | Egress is not comprehensively restricted by the current ingress-focused policy set. | 3 | 3 | 9 | Sam Whitfield | Open: Evaluate whether additional egress restrictions are required and document necessary DNS and database traffic before implementing restrictions. |
| R-07 | The application and database depend on a single VM, creating a single point of failure. | 3 | 4 | 12 | Marcus Reyes | Accepted for the non-production course scope only. The final demonstration uses a team member's local VM. Additional infrastructure is outside the project scope. Maintain reproducible deployment and recovery instructions. Reassess before production use. |
| R-08 | Floating image tags can make a rebuild use different upstream content than the original deployment. | 3 | 3 | 9 | Platform Team engineer | Open: Pin reviewed image versions or digests and record the application image tag with each evidence run. |
| R-09 | Evidence can become stale or misleading if copied from the original VM instead of regenerated after rebuild. | 3 | 4 | 12 | Elena Brandt | Open: Generate fresh evidence on the local demonstration VM, record the commit and Kubernetes context, and validate control matrix statuses against the new results. |

### R-01 before-image findings mapped to C-05

These are before-image findings and their comparison with the after-image
results supplied for this update. All map to **C-05: Flask image has no
untriaged HIGH or CRITICAL vulnerabilities** in `controls.csv`; they are not
separate controls. CVEs repeated across packages are grouped below. Fixed
versions are scanner-reported candidates, not proof that an upgrade was
applied.

| CVE(s) | Affected package(s) and before-image version(s) | Fixed version listed in before scan | After-image result | Control |
|---|---|---|---|---|
| CVE-2026-76642, CVE-2026-78408, CVE-2026-78409, CVE-2026-78410 | `bsdutils`, `libblkid1`, `liblastlog2-2`, `libmount1`, `libsmartcols1`, `libuuid1`, `mount`, `util-linux` 2.41.5-0+deb13u1; `login` 1:4.16.0-2+really2.41.5-0+deb13u1 | None listed | Still listed | C-05 |
| CVE-2026-12064, CVE-2026-8458 | `curl`, `libcurl4t64` 8.14.1-2+deb13u7 | None listed | Still listed | C-05 |
| CVE-2026-54369 | `libacl1` 2.3.2-2+b1 | None listed | Still listed | C-05 |
| CVE-2026-136270 | `libc-bin`, `libc6` 2.41-12+deb13u5 | 2.41-12+deb13u6 | Not in supplied after list | C-05 |
| CVE-2025-69720 | `libncursesw6`, `libtinfo6`, `ncurses-base`, `ncurses-bin` 6.5+20250216-2 | None listed | Still listed | C-05 |
| CVE-2026-119373, CVE-2026-119374, CVE-2026-119379 | `libsqlite3-0` 3.46.1-7+deb13u2 | None listed | Still listed | C-05 |
| CVE-2026-107494, CVE-2026-124709 | `libssl3t64`, `openssl`, `openssl-provider-legacy` 3.5.9-1~deb13u1 | 3.5.10-1~deb13u1 | Not in supplied after list | C-05 |
| CVE-2026-16742 | `libsystemd0`, `libudev1` 257.13-1~deb13u1 | None listed | Still listed | C-05 |
| CVE-2026-124851 | `libzstd1` 1.5.7+dfsg-1 | 1.5.7+dfsg-1+deb13u1 | Not in supplied after list | C-05 |
| CVE-2026-9538 | `perl-base` 5.40.1-6+deb13u1 | None listed | Still listed | C-05 |
| CVE-2026-23949 | `jaraco.context` 5.3.0 | 6.1.0 | Still listed at 5.3.0 | C-05 |
| CVE-2026-24049 | `wheel` 0.45.1 | 0.46.2 | Still listed at 0.45.1 | C-05 |

**Comparison:** The supplied before list has 62 package-CVE entries across 19
distinct CVE IDs; the after list has 53 entries across 15 IDs. That is 9 fewer
package-CVE entries (14.5%) and 4 fewer distinct CVE IDs (21.1%). The four
IDs absent from the after list are CVE-2026-136270, CVE-2026-107494,
CVE-2026-124709, and CVE-2026-124851. This is consistent with remediation,
but confirm their absence and the upgraded package versions in the actual
after-image JSON report before claiming they were fixed.

The after list still contains all 15 remaining CVE IDs at HIGH severity.
Two have fixed versions listed but remain on the older versions:
`jaraco.context` 5.3.0 (6.1.0 listed) and `wheel` 0.45.1 (0.46.2 listed).
The other 13 have no fixed version listed in the supplied results.

#### Why Trivy lists no fixed version for the 13 residual CVEs

The installed OS packages are Debian 13 (Trixie) packages (`+deb13` versions).
Trivy's empty `FixedVersion` means its database does not list a fixed version
for that package in the detected release; it does not mean that no upstream
fix exists. On 10 December 2026, the Debian Security Tracker marked the
affected Trixie versions as vulnerable. For several issues, fixed versions
are recorded only in newer releases (unstable/Forky), not in Trixie's package
stream. Debian labels several as `no-dsa`/minor and has postponed the Perl
issue while upstream regressions are resolved. `apt-get upgrade` in this image
can only install versions offered by its configured Trixie repositories, so
it cannot install a fix that has not been released for Trixie.

| Residual CVE(s) | Debian-tracker status for the installed Trixie package | Why no Trixie fixed version is listed / residual treatment |
|---|---|---|
| [CVE-2026-76642](https://security-tracker.debian.org/tracker/CVE-2026-76642), [CVE-2026-78408](https://security-tracker.debian.org/tracker/CVE-2026-78408), [CVE-2026-78409](https://security-tracker.debian.org/tracker/CVE-2026-78409), [CVE-2026-78410](https://security-tracker.debian.org/tracker/CVE-2026-78410) (`util-linux`) | Trixie `2.41.5-0+deb13u1`: vulnerable; tracker marks the Trixie issues `no-dsa`/minor. | Fixes are recorded in newer unstable/Forky versions, not the installed Trixie version. Residual until Debian publishes a supported Trixie update or the project adopts a supported base release containing the fix. |
| [CVE-2026-12064](https://security-tracker.debian.org/tracker/CVE-2026-12064), [CVE-2026-8458](https://security-tracker.debian.org/tracker/CVE-2026-8458) (`curl`) | Trixie `8.14.1-2+deb13u7`: vulnerable; tracker marks the Trixie issues `no-dsa`/minor. | Fixed versions are recorded in newer unstable/Forky curl packages, not for the installed Trixie version. Rescan after a supported Trixie update; don't mix releases just to take the newer package. |
| [CVE-2026-54369](https://security-tracker.debian.org/tracker/CVE-2026-54369) (`acl`) | Trixie `2.3.2-2`: vulnerable. | Tracker says the fix is to land in unstable first and then a point release; it is not being backported as an individual patch. Residual pending that supported update. |
| [CVE-2025-69720](https://security-tracker.debian.org/tracker/CVE-2025-69720) (`ncurses`) | Trixie `6.5+20250216-2`: vulnerable; tracker marks it `no-dsa`/minor. | Fixed versions are listed in newer unstable/Forky ncurses, not for the installed Trixie version. Recheck on Trixie package updates. |
| [CVE-2026-119373](https://security-tracker.debian.org/tracker/CVE-2026-119373), [CVE-2026-119374](https://security-tracker.debian.org/tracker/CVE-2026-119374), [CVE-2026-119379](https://security-tracker.debian.org/tracker/CVE-2026-119379) (`sqlite3`) | Trixie `3.46.1-7+deb13u2`: vulnerable; tracker marks the issues `no-dsa`/minor. | Fixes are listed in newer sqlite3 releases, not for the installed Trixie version. Residual pending a supported Trixie update or adoption of a supported base release with the fix. |
| [CVE-2026-16742](https://security-tracker.debian.org/tracker/CVE-2026-16742) (`systemd`) | Trixie `257.13-1~deb13u1`: vulnerable; tracker marks it `no-dsa`/minor. | A fix is listed in newer systemd releases, not for the installed Trixie version. Recheck Debian's tracker and package stream at the next image refresh. |
| [CVE-2026-9538](https://security-tracker.debian.org/tracker/CVE-2026-9538) (`perl`) | Trixie `5.40.1-6+deb13u1`: vulnerable; tracker marks it postponed pending resolution of upstream regressions. | A fixed version is listed in a newer Perl release, but Debian has postponed the Trixie update. Residual until the upstream issue is resolved and Debian provides a supported package update. |

These are **open residual risks**, not accepted risks: Sam Whitfield owns
tracking the Debian package updates, rebuilding the image, and rescanning.
Recheck the linked tracker entries and the image's configured APT sources at
each review. Do not install packages from unstable/Forky into the Trixie image
without an approved, tested base-image migration. If no supported update is
available, document the operational impact and compensating controls; Elena
Brandt must review any formal risk acceptance.

#### Remediation versions for CVEs with fixes listed

| CVE(s) | Affected package(s) | Scanner-reported fixed version | After-list status / next action |
|---|---|---|---|
| CVE-2026-136270 | `libc-bin`, `libc6` | 2.41-12+deb13u6 | Not in supplied after list; verify installed versions in the after-image report. |
| CVE-2026-107494, CVE-2026-124709 | `libssl3t64`, `openssl`, `openssl-provider-legacy` | 3.5.10-1~deb13u1 | Not in supplied after list; verify installed versions in the after-image report. |
| CVE-2026-124851 | `libzstd1` | 1.5.7+dfsg-1+deb13u1 | Not in supplied after list; verify installed version in the after-image report. |
| CVE-2026-23949 | `jaraco.context` | 6.1.0 | Still present at 5.3.0; update the Python dependency and rescan. |
| CVE-2026-24049 | `wheel` | 0.46.2 | Still present at 0.45.1; update the Python dependency and rescan. |

The first three rows disappeared from the supplied after list and are
consistent with the OS package upgrade in the current Dockerfile; confirm the
actual installed versions before claiming remediation. The last two fixes are
available in the scanner output but were not applied in the supplied after
image.

**Triage:** Update `jaraco.context` and `wheel` to the listed fixed versions,
rebuild, and rescan. For the 13 Trixie residual CVEs, monitor for supported
Debian updates and reassess applicability when the base image changes. Keep
C-05 at `Fail` until the before/after reports are attached to the control and
all remaining findings have a documented disposition.

**Evidence limitation:** The supplied findings did not include the evidence
directory, image tags or digests, scan date, or Trivy database timestamp. Add
those details and link both actual JSON reports under C-05 in `controls.csv`
before using this comparison as final audit evidence.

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
