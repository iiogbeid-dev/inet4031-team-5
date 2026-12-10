# Architecture and Evidence Flow

## Shared VM deployment

```mermaid
flowchart TB
    subgraph VM["Team 5 Shared VM (RHEL)"]
        subgraph K3D["k3d cluster: team-5 (K3s)"]
            IN["nginx ingress / service"]
            APP["Flask Deployment\nweek-2-flask:latest"]
            DB["PostgreSQL Deployment\npersistent volume"]
            PROM["Prometheus\nmonitoring namespace"]
            IN --> APP
            APP --> DB
            PROM --> APP
        end
        TOOLS["Host CLI tools\nkubectl, Trivy, gitleaks,\nkube-score, Checkov, jq"]
        REPO["Git repository\nmanifests/, week-2/app/"]
        COLLECT["collect-evidence.sh"]
        EVID["evidence/<UTC timestamp>/"]
        REPO --> COLLECT
        TOOLS --> COLLECT
        K3D --> COLLECT
        COLLECT --> EVID
        CM["controls.csv"]
        RR["risk-register.md"]
        POL["policies/"]
        EVID --> CM
        CM --> RR
        POL --> CM
    end
    CLIENT["Course users"] -->|"Team 5 port 8095"| IN
```

The app and cluster are existing course components. The new governance
components are the control matrix, risk register, policies, runbook,
architecture description, QA report, and evidence collector/output.

## End-to-end build and scan workflow

Follow this Shared VM workflow from a clean checkout through reviewed,
timestamped security evidence. The runbook contains the exact commands and
recovery steps for each stage.

```mermaid
flowchart TD
    START([Start]) --> REPO["Use existing checkout or clone repository"]
    REPO --> PREFLIGHT["Preflight: repository root, Docker access,\nrequired tools, Team 5 context"]
    PREFLIGHT --> CLUSTER{"team-5 cluster ready?"}
    CLUSTER -- "No" --> CREATE["Create k3d team-5 cluster"]
    CLUSTER -- "Yes" --> BUILD
    CREATE --> BUILD["Build Flask image from week-2/app"]
    BUILD --> IMPORT["Import image into k3d team-5"]
    IMPORT --> APPLY["Apply manifests/"]
    APPLY --> READY["Wait for Flask, DB, and nginx rollouts"]
    READY --> PROM["Install or verify Prometheus"]
    PROM --> HEALTH{"Environment checkpoint\nand /health pass?"}
    HEALTH -- "No" --> FIXDEPLOY["Troubleshoot, fix, and redeploy"]
    FIXDEPLOY --> READY
    HEALTH -- "Yes" --> BEFORE["Build before image from pre-remediation\nDockerfile in Git history"]
    BEFORE --> TAGS["Select live Deployment image as after image;\nconfirm before and after image IDs differ"]
    TAGS --> COLLECT["Set CYBER_IMAGE_BEFORE and run\ncollect-evidence.sh"]
    COLLECT --> IMAGE["Trivy: before image, after image,\nand Kubernetes manifests"]
    COLLECT --> REPO_SCAN["Gitleaks: full Git history\nwith redacted report"]
    COLLECT --> CONFIG["Checkov: manifest policy checks"]
    COLLECT --> LIVE["Live cluster checks: deployments,\nkube-score, RBAC, NetworkPolicy"]
    IMAGE --> OUTPUT["Timestamped evidence folder:\nreports, command logs, summary, metadata"]
    REPO_SCAN --> OUTPUT
    CONFIG --> OUTPUT
    LIVE --> OUTPUT
    OUTPUT --> REVIEW["Review actual findings and run status;\nconfirm required scans ran"]
    REVIEW --> TRIAGE["Compare before/after findings;\nmap results to controls.csv"]
    TRIAGE --> ACTION{"Unresolved findings\nor failed controls?"}
    ACTION -- "Yes: fix where feasible" --> REMEDIATE["Remediate code, image, or manifests;\nrecord accepted risks with owner and rationale"]
    REMEDIATE --> BUILD
    ACTION -- "No; evidence reconciled" --> PACKAGE["Finalize controls.csv, risk-register.md,\npolicies, and presentation evidence"]
    PACKAGE --> CLEANUP["After the demo, delete only the\nTeam 5 cluster if required"]
    CLEANUP --> DONE([Complete])
```

The collector runs its checks as one bounded evidence-collection run; the
branches above group the kinds of checks and are not a promise of parallel
execution. A successful scanner command does not mean there were no findings.
Use the reports and summary to determine status, and do not mark a control as
passing when its evidence is missing or a scan was not run. The collector does
not verify GitHub branch protection or CI results; retain those as separate
process evidence when required.

## What we changed and why

- Added a collector that records command, output, exit status, and commit context
  into a fresh UTC-stamped evidence directory.
- Captured actual RBAC predictions/results and two default-deny NetworkPolicy
  probes using temporary, resource-limited test pods.
- Separated an explicitly supplied before-image from the live after-image so a
  scan comparison cannot silently compare an image to itself.
- Added governance documents linking control IDs to test evidence and the
  responsible Harborlight role.

The scanner outputs and cluster observations are environment-specific. A
missing scanner or before-image is recorded as not run; it is not represented as
a passing control.


## Final Demonstration Environment

Throughout the project, we used the shared VM to build our
environment and test our security controls. For our final
presentation, we decided to use Obehi's local VM to demonstrate
how our environment can be taken down and rebuilt using GitHub.

We'll keep the evidence from our shared VM to show the work
we completed throughout the project and what we found during
our security testing.
