# Cybersecurity Governance Deliverables

This folder is a submission snapshot of Team 5's cybersecurity governance
track. The canonical working files remain in the parent directory,
[`../`](../). Refresh this snapshot after changing the canonical files. Run
the commands in `RUNBOOK.md` from the repository root, not from this folder.

## Deliverables

- `RUNBOOK.md` — operate, check, and recover the implementation.
- `TOOL-VERSIONS.txt` and `requirements.txt` — recorded tool versions and
  Python package requirements.
- `ARCHITECTURE.md` — architecture and build-to-scan workflow diagrams.
- `REPOSITORY-README.md` — snapshot of the repository's top-level README,
  including its "How to Run This" section.
- `docs/qa-report-final.md` and `docs/final-sprint-retrospective.md`.
- `REBUILD-GAPS.md` — rebuild gap log.
- `controls.csv` and `risk-register.md`.
- `policies/` — access control, network security, and vulnerability/secrets
  policies.
- `collect-evidence.sh` and `env-checkpoint.sh`.
- `ansible/governance-run.yml` and `ansible/README.md` — gated rebuild-and-scan
  automation and its run instructions. The playbook is not to be run on the
  Shared VM unless the course prohibition is explicitly changed.
- `evidence/` — selected before/after scan reports, RBAC and NetworkPolicy
  outputs, and redacted Gitleaks reports.
- `ADR.md` and `docs/README.md` — supporting track documentation.

The application source and Kubernetes manifests remain at the repository root
in `week-2/app/` and `manifests/`; the runbook assumes those paths.

## Evidence notes

- `evidence/20261120T023920Z/` is the run referenced by the existing control
  matrix evidence paths.
- `evidence/20261210T070344Z/` is the newer Shared VM run. Its
  `image-targets.txt` identifies the after image as a candidate and explicitly
  says it is not asserted to be deployed. Do not present it as proof that the
  after image was running in Kubernetes.
- That newer run completed in 68 seconds, but its summary records Gitleaks
  findings/command failure, Checkov not run, and temporary-resource cleanup
  failure. The accompanying evidence README says the Gitleaks findings were
  reviewed as public-key false positives. Resolve or document the collector
  issues before claiming a clean evidence run.
- The evidence reports are environment- and date-specific. Re-run the
  collector on the rebuilt VM and update `controls.csv` with the resulting
  evidence paths before final sign-off.

## Submission status

This packaging step creates a local snapshot only. It does not create a Git
commit or merge a pull request; complete the required RHEL review/PR workflow
separately.
