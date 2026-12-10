# QA Report: Final Sprint, Cybersecurity and Governance

| Field | Details |
|---|---|
| Team | Team 5 |
| Environment | Shared RHEL VM |
| Kubernetes context | k3d-team-5 |
| QA lead | Obehi |
| Tester | Ajibola Ogunbanwo |
| Commit tested | c277ce8 |
| Date tested | December 10, 2026 |

## Test Cases

### TC-01: Control Matrix

| Field | Value |
|---|---|
| Criterion | 1 |
| Expected | At least 15 controls with documented statuses and evidence |
| Actual | 17 controls: 12 Pass and 5 Fail |
| Status | Pass for documentation structure |
| Evidence | controls.csv |

We reviewed our control matrix and confirmed that every control had an evidence reference. After running the security checks again, we updated four controls from Fail to Pass based on our RBAC and NetworkPolicy results.

### TC-02: Image and Manifest Scanning

| Field | Value |
|---|---|
| Criterion | 2 |
| Expected | Reduce HIGH and CRITICAL findings by at least one |
| Actual | 14 fewer findings |
| Status | Reduction demonstrated |
| Evidence | evidence/20261210T070344Z/trivy-image-before.json, trivy-image-after.json, trivy-manifests.json |

| Severity | Before | After |
|---|---:|---:|
| HIGH | 131 | 118 |
| CRITICAL | 1 | 0 |
| Total | 132 | 118 |

We used Trivy to scan our original Flask image and the remediated image. Our total number of HIGH and CRITICAL findings decreased by 10.6%, and we no longer had any CRITICAL findings in the remediated image.

We also completed a scan of our Kubernetes manifests. Although we reduced the number of vulnerabilities, there are still findings that need to be reviewed. The remediated image was scanned separately, and we didn't verify that it was deployed or confirm the original baseline build commit.

### TC-03: Secrets Scanning

| Field | Value |
|---|---|
| Criterion | 3 |
| Expected | Zero unresolved credential exposures |
| Actual | 10 findings, 8 false positives, 2 confirmed exposures in the original assessment |
| Status | Fail |
| Evidence | evidence/gitleaks/README.md, evidence/gitleaks/gitleaks-redacted.json |

We used Gitleaks to scan our Git history for exposed credentials. Two findings were associated with our MinIO and Restic backup credentials. We removed the credential assignments from the current tracked file and documented the findings in our risk register.

However, we haven't verified credential rotation, so this control remains marked as Fail. Our latest scan also returned 10 findings.

### TC-04: RBAC Verification

| Field | Value |
|---|---|
| Criterion | 4 |
| Expected | All eight permission checks match their expected results |
| Actual | 8 out of 8 passed |
| Status | Pass |
| Evidence | evidence/20261210T070344Z/rbac-checks.txt |

| ServiceAccount | Action | Resource | Expected | Actual |
|---|---|---|---|---|
| flask-app | get | configmaps | yes | yes |
| flask-app | list | configmaps | yes | yes |
| flask-app | get | secrets | no | no |
| flask-app | get | pods | no | no |
| flask-app | create | configmaps | no | no |
| default | get | configmaps | no | no |
| default | get | secrets | no | no |
| default | get | pods | no | no |

All eight checks matched our expected results. We confirmed that Flask had access to the required ConfigMaps but couldn't access Secrets or perform unauthorized actions covered by our tests.

### TC-05: NetworkPolicy Verification

| Field | Value |
|---|---|
| Criterion | 4 |
| Expected | Unauthorized workloads cannot connect to the database |
| Actual | Both unauthorized connections were blocked |
| Status | Pass |
| Evidence | evidence/20261210T070344Z/netpol-tests.txt |

We tested database connectivity from unauthorized pods in two different namespaces. Both connections were refused, while our Flask application was able to connect successfully. This shows that our tested network restrictions worked as expected.

### TC-06: Governance and Evidence Collection

| Field | Value |
|---|---|
| Criterion | 5 |
| Expected | At least 8 risks, 3 policies, and evidence collection under 5 minutes |
| Actual | 9 risks, 3 policies, 68 seconds |
| Status | Partially met |
| Evidence | risk-register.md, policies/, evidence/20261210T070344Z/summary.txt |

We documented nine risks and created three security policies covering access control, network security, and vulnerability and secrets management.

Our evidence collection script completed in 68 seconds, which was within the five-minute requirement. However, Gitleaks returned findings, Checkov didn't run, and the collector reported other failures. The temporary test resources were successfully removed despite the cleanup timeouts.

### TC-07: Environment Rebuild

The tests documented in this report were conducted on our shared VM. We haven't independently verified these results on the rebuilt local VM.

## Success Criteria Verification

| Criterion | Result |
|---|---|
| 15 or more documented security controls | Met for documentation structure |
| Before and after image scans and manifest scanning | Reduction demonstrated |
| Zero unresolved secrets | Not met |
| Eight RBAC checks and two negative network tests | Met on shared VM |
| Risk register, policies, and evidence collection | Partially met |

## Rework Required

| Control | Required Action |
|---|---|
| C-05 | Review remaining vulnerabilities |
| C-13 | Rotate exposed credentials and test backup restoration |
| C-14 | Complete Checkov scanning and review findings |
| C-15 | Verify branch protection and CI checks |
| C-17 | Address evidence collection failures |

## Conclusion

Overall, our testing showed that we were able to improve the security of our existing environment and provide evidence supporting our controls. We reduced our vulnerability findings, verified access permissions and network restrictions, and documented risks that we weren't able to fully address.

While there are still areas that need improvement, our documentation gives the team and an auditor a better understanding of our current security posture and what needs to be addressed moving forward.

**Overall status:** Rework required.

**Tested by:** Ajibola Ogunbanwo

**Date:** December 10, 2026
