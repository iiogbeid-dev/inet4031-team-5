# INET 4031: Team 5 Repository

This is the semester-long repository for our team's INET 4031 Systems Administration
project: an incident-tracking application built and operated across nine weeks,
moving from Docker Compose through Kubernetes, Infrastructure as Code, CI/CD,
observability, security hardening, and backup/recovery.

**The full in-depth lab instructions for every week are in the "Wiki" tab of each week's lab repository.**

## Environment at a glance

![Team 5 governance environment architecture](docs/governance-architecture.svg)

Users reach the app through nginx. Flask talks to PostgreSQL, while Prometheus
scrapes Flask metrics. The Ansible playbook builds and deploys the environment;
the evidence collector checks it and saves reports in the repository.

## Controls covered by evidence

The collector checks the controls below. C-15 and C-16 need separate review;
they are not passed just because the collector completes.

![Evidence collection controls](docs/evidence-controls.svg)

See [`controls.csv`](capstone/cybersecurity-governance/controls.csv) for the
control descriptions, current status, and evidence paths.

## Team

**Team Name:** 5

**Team Number:** 5

**Roster:**

| Name | 
|------|
|Ajibola|
|Obehi |
|Megan |
|Jechuly|
|Sadiq|



See `team-charter.md` for role assignments and the 7-sprint rotation schedule.

## Directory Structure

```
README.md              - this file
team-charter.md         - team roles, rotation schedule, operating agreements
ansible/                - playbook that grows one role per week (Weeks 1-4)
scripts/                - validation check scripts, one per week
docs/                   - sprint retrospectives, environment log, acceptance criteria, QA reports
week-1/ .. week-9/      - per-week working directories (some weeks' real deliverables
                          live in top-level dirs instead - manifests/, infrastructure/,
                          .github/workflows/ - see each week-N README for specifics)
```

## Getting Each Week's Starter Content

Starting Week 2, each week has a corresponding `inet4031-week0N` repo with starter
and reference files for that week. You pull only what you need from it into this one
repo, it will never replace this repository.

## Team Documents

**Google Doc:** https://docs.google.com/document/d/1E9aBJ_7PBr31woAIbSlTFrklVGIhTFYxEqSZ7CEm2-c/edit?tab=t.0

All sprint reflections, screenshots, and storage-check output are recorded in this
document as each week's wiki directions require.

## Getting Started

1. Read the Week 1 wiki directions completely before beginning.
2. Follow Part 1, then Part 2, then Part 3 in order.
3. Before submitting, run `./scripts/check-week1.sh` from the repo root to verify
   all Week 1 requirements are met.
4. Reference `docs/qa-report-1.md` for the sign-off checklist.

## Governance Demo

### Start here: build with Ansible

Run this first, from the repository root on the team's authorized local demo
VM, with the tools listed in the
[governance runbook](capstone/cybersecurity-governance/RUNBOOK.md) available.
Do not run Ansible or OpenTofu on the Shared VM.

```bash
docker info
ansible-playbook --syntax-check \
  capstone/cybersecurity-governance/ansible/governance-run.yml
ansible-playbook \
  capstone/cybersecurity-governance/ansible/governance-run.yml \
  -e governance_ansible_authorized=true
```

The playbook changes the cluster. The authorization flag is an acknowledgement
only; it does not grant permission.

**Expected:** `docker info` prints Docker server details, and the syntax check
prints the playbook name without an error. On a successful environment setup,
the playbook recap shows the completed tasks. A collector finding can still
make the playbook finish with a non-zero status; use the evidence summary to
see what failed.

### What the playbook does

1. Checks the authorization flag, repository files, required tools, and Docker
   access.
2. Creates the `team-5` k3d cluster if it is missing, selects
   `k3d-team-5`, and waits for the nodes.
3. Builds the before image from Git history and the current after image. It
   stops if the image IDs are the same.
4. Imports the after image, applies the app and security manifests, waits for
   the Flask, database, and nginx deployments, and checks `/health`.
5. Installs Prometheus if its Service is missing, then waits for it and
   verifies the Service.
6. Sets up Checkov if it is missing, runs the Environment Checkpoint, and
   starts the evidence collector.

#### Example from the playbook

This task pair applies the Kubernetes YAML and waits for each app deployment:

```yaml
- name: Apply application and security manifests
  ansible.builtin.command:
    argv:
      - kubectl
      - apply
      - -f
      - manifests/
  args:
    chdir: "{{ repo_root }}"

- name: Wait for application workloads
  ansible.builtin.command:
    argv:
      - kubectl
      - rollout
      - status
      - "deployment/{{ item }}"
      - --namespace=default
      - --timeout=120s
  loop:
    - flask
    - db
    - nginx
  changed_when: false
```

In plain terms, Ansible runs `kubectl apply -f manifests/` from the repository
root, then checks Flask, the database, and nginx one by one. It continues when
each deployment is ready; a timeout or rollout failure stops the playbook.
The full task list is in
[`governance-run.yml`](capstone/cybersecurity-governance/ansible/governance-run.yml).

**Expected:** `kubectl apply` reports resources as `created`, `configured`, or
`unchanged`, and each rollout reports `successfully rolled out`.

### Expected results

- The active context is `k3d-team-5`; cluster nodes and app deployments are
  ready.
- The application health endpoint returns HTTP `200`.
- The Environment Checkpoint reports `8 passed, 0 failed`.
- The collector prints a summary and writes reports to a new timestamped
  folder under `capstone/cybersecurity-governance/evidence/`.

The collector can report scan findings or failed checks, so the Ansible run
may end with a non-zero status. Review the summary and reports; don't treat
findings or missing scans as passes.

### Run the evidence collector again

The playbook runs the collector for you. To collect a fresh set of reports
later, first confirm the Team 5 context, a healthy Flask deployment, and the
local before-image tag:

```bash
test "$(kubectl config current-context)" = "k3d-team-5" || {
  echo "Select the Team 5 context before continuing" >&2
  exit 1
}
kubectl rollout status deployment/flask -n default --timeout=120s || exit 1
docker image inspect week-2-flask:before --format '{{.Id}}'
```

**Expected:** the context check succeeds, the Flask rollout completes, and
Docker prints the before image's `sha256` ID. If the before image is missing,
rebuild it from the pre-remediation Dockerfile:

```bash
git show 9ebf6eb:week-2/app/Dockerfile > /tmp/Dockerfile.before
docker build --network host -f /tmp/Dockerfile.before \
  -t week-2-flask:before week-2/app
```

**Expected:** `docker build` completes and creates `week-2-flask:before`.
Then rerun the collector from the repository root:

```bash
CYBER_IMAGE_BEFORE=week-2-flask:before \
  ./capstone/cybersecurity-governance/collect-evidence.sh
```

The collector uses the live Flask Deployment as the after image by default.
It records node and deployment details, scans both images and the manifests,
runs Gitleaks with redaction, Checkov, kube-score, RBAC checks, and
NetworkPolicy tests, then saves a new folder under
`capstone/cybersecurity-governance/evidence/`. Missing scanners are marked as
not run. NetworkPolicy tests create temporary pods and a temporary namespace,
which the script attempts to remove when it finishes. It does not update
`controls.csv`.

**Expected:** the script prints a summary and the new evidence folder path.
Check `summary.txt` for completed, failed, or not-run checks. The exit status
can be non-zero when there are findings or a test/scanner error; inspect the
reports rather than treating that status or a missing report as a pass. Each
run gets a new timestamped folder and leaves previous reports untouched.

Use the team's saved Shared VM evidence to discuss course work completed
there. The rest of the demo shows the app, breaks down the local demo cluster,
and rebuilds it from GitHub.

### 2. Check the running environment

Run the checkpoint:

```bash
bash capstone/cybersecurity-governance/env-checkpoint.sh
```

**Expected:** `Result: 8 passed, 0 failed`. The script saves a timestamped
report under `capstone/cybersecurity-governance/evidence/`.

Show the app and its health endpoint:

```bash
kubectl get deployments,services,pods -n default -o wide
curl -i http://localhost:8095/health
```

**Expected:** Flask shows `3/3` ready, and the database and nginx show `1/1`
ready. The health request returns HTTP `200`. To show Prometheus, run this in
one terminal:

```bash
kubectl port-forward -n monitoring svc/prometheus-server 9095:80
```

**Expected:** kubectl prints a `Forwarding from 127.0.0.1:9095 -> 80` message.
Keep this terminal open while you query Prometheus.

Then query it in another terminal:

```bash
PROM_URL=http://localhost:9095 ./week-5/pq.sh 'up'
```

**Expected:** the query returns metric results with active targets, typically
shown with `-> 1`. Stop the port-forward with Ctrl+C.

### 3. Show the security controls

Show the live Flask security settings, ServiceAccount, RBAC, and policies:

```bash
kubectl get deployment flask -n default \
  -o 'jsonpath={.spec.template.spec.containers[0].securityContext}{"\n"}'
kubectl get deployment flask -n default \
  -o 'jsonpath={.spec.template.spec.serviceAccountName}{"\n"}'
kubectl get serviceaccount flask-app -n default \
  -o 'jsonpath={.automountServiceAccountToken}{"\n"}'
kubectl auth can-i get configmaps \
  --as=system:serviceaccount:default:flask-app -n default
kubectl auth can-i get secrets \
  --as=system:serviceaccount:default:flask-app -n default
kubectl get networkpolicy -n default
```

**Expected:** the security context shows UID `1000`, `runAsNonRoot: true`,
`readOnlyRootFilesystem: true`, `allowPrivilegeEscalation: false`, and dropped
`ALL` capabilities. The ServiceAccount is `flask-app`, its automatic token
mount is `false`, `can-i get configmaps` returns `yes`, and `can-i get
secrets` returns `no`. The policy list includes `default-deny-ingress` and
specific allow rules.

#### Verify Gitleaks

The Ansible evidence collector scans the full Git history and saves a
redacted JSON report. First check that this is a full Git checkout:

```bash
git rev-parse --is-shallow-repository
```

**Expected:** `false`. If it prints `true`, fetch the full history or use a
full clone before relying on the Gitleaks result.

Find the latest evidence folder and check the status and finding count without
printing secret values:

```bash
EVIDENCE_DIR="$(find capstone/cybersecurity-governance/evidence \
  -mindepth 1 -maxdepth 1 -type d -name '20*Z' -print | sort | tail -n 1)"
test -n "$EVIDENCE_DIR" || {
  echo "No timestamped evidence folder found" >&2
  exit 1
}
grep -F 'Full-history gitleaks:' "$EVIDENCE_DIR/summary.txt"
test -s "$EVIDENCE_DIR/gitleaks-report.json" || {
  echo "Gitleaks report is missing; check summary.txt and gitleaks.log" >&2
  exit 1
}
jq 'length' "$EVIDENCE_DIR/gitleaks-report.json"
```

**Expected:** the summary says whether Gitleaks completed, found issues, or
failed. `jq` prints the number of redacted findings: `0` means none were
reported; a number above `0` means review and triage those findings. If the
scanner was not run, do not count the control as passing. Do not print or share
unredacted secrets.

#### Verify Flask runs as a non-root user

Run `id` inside a live Flask pod, then check the app endpoint:

```bash
kubectl exec deployment/flask -n default -- id -u
kubectl exec deployment/flask -n default -- id -un
curl -i http://localhost:8095/health
```

**Expected:** the commands print UID `1000`, username `appuser`, and HTTP
`200`. Together with the Deployment security context shown above, this
confirms Flask is running as the non-root user and the app still responds.

#### Compare the image findings

The collector saves the Trivy reports as
`trivy-image-before.json` and `trivy-image-after.json`. From the repository
root, run these commands immediately after Ansible finishes. They select the
latest collector folder and compare the HIGH/CRITICAL counts:

```bash
EVIDENCE_DIR="$(find capstone/cybersecurity-governance/evidence \
  -mindepth 1 -maxdepth 1 -type d -name '20*Z' -print | sort | tail -n 1)"
if [ -z "$EVIDENCE_DIR" ]; then
  echo "No timestamped evidence folder found" >&2
  exit 1
fi
test -s "$EVIDENCE_DIR/trivy-image-before.json" &&
  test -s "$EVIDENCE_DIR/trivy-image-after.json" || {
    echo "Before/after Trivy report is missing; check summary.txt and logs" >&2
    exit 1
  }

cat "$EVIDENCE_DIR/image-targets.txt"
printf 'Before HIGH/CRITICAL: '
jq '[.Results[]?.Vulnerabilities[]? |
  select(.Severity == "HIGH" or .Severity == "CRITICAL")] | length' \
  "$EVIDENCE_DIR/trivy-image-before.json"
printf 'After HIGH/CRITICAL: '
jq '[.Results[]?.Vulnerabilities[]? |
  select(.Severity == "HIGH" or .Severity == "CRITICAL")] | length' \
  "$EVIDENCE_DIR/trivy-image-after.json"
```

**Expected:** `image-targets.txt` identifies the baseline and live after-image
tags. The two commands print numeric HIGH/CRITICAL counts. The after-image
count should be lower when the package upgrade fixes findings; the exact
counts can change as image packages and vulnerability data are updated.

To see which findings remain, print the CVE, severity, package, and versions:

```bash
printf '\nBEFORE\n'
jq -r '.Results[]?.Vulnerabilities[]? |
  select(.Severity == "HIGH" or .Severity == "CRITICAL") |
  [.VulnerabilityID, .Severity, .PkgName, .InstalledVersion,
   (.FixedVersion // "no fix listed")] | @tsv' \
  "$EVIDENCE_DIR/trivy-image-before.json"
printf '\nAFTER\n'
jq -r '.Results[]?.Vulnerabilities[]? |
  select(.Severity == "HIGH" or .Severity == "CRITICAL") |
  [.VulnerabilityID, .Severity, .PkgName, .InstalledVersion,
   (.FixedVersion // "no fix listed")] | @tsv' \
  "$EVIDENCE_DIR/trivy-image-after.json"
```

**Expected:** each listed finding is a tab-separated CVE ID, severity,
package, installed version, and fixed version. Compare the entries, not just
the totals. Findings that remain or increase need to be explained; a
successful scan command does not mean the image has no vulnerabilities.

For the Ansible run, confirm `image-targets.txt` lists `week-2-flask:before`
as the before image and `week-2-flask:latest` as the live after image. The
before image is built from commit `9ebf6eb`, before the Dockerfile package
upgrade was added. The after image is built from the current Dockerfile, which
runs `apt-get upgrade -y --no-install-recommends`, and is the image imported
and deployed by the playbook. Trivy scans both so you can see which
HIGH/CRITICAL findings were removed and which remain. Base-image packages and
vulnerability data change over time, so don't expect a fixed count.

Also review the RBAC and NetworkPolicy results. Trace a result to
[`controls.csv`](capstone/cybersecurity-governance/controls.csv) and discuss
one item in [`risk-register.md`](capstone/cybersecurity-governance/risk-register.md).

### 4. Break the environment

This deletes the Team 5 cluster, including its workloads, database data, and
Prometheus history. Check the context before deleting:

```bash
kubectl config current-context
k3d cluster delete team-5
k3d cluster list
```

**Expected:** the context is `k3d-team-5` before deletion, and `team-5` is no
longer listed afterward. Delete only this cluster.

### 5. Rebuild from GitHub

Clone a fresh copy of the repository. Sign in to GitHub first if required:

```bash
cd ~
git clone https://github.com/iiogbeid-dev/inet4031-team-5.git inet4031-team-5-demo
cd inet4031-team-5-demo
```

**Expected:** Git clones the repository into `~/inet4031-team-5-demo`, and
`cd` changes into that fresh checkout.

Create the cluster and wait for its nodes:

```bash
docker info
k3d cluster create team-5 --agents 2 --port "8095:80@loadbalancer" \
  --k3s-arg "--disable=traefik@server:0" --subnet 100.97.5.0/24
kubectl config use-context k3d-team-5
kubectl wait --for=condition=Ready nodes --all --timeout=180s
```

**Expected:** the `team-5` cluster is created, the active context is
`k3d-team-5`, and the wait command reports that all nodes are ready.

Build and deploy the application:

```bash
docker build --network host -t week-2-flask:latest week-2/app
k3d image import week-2-flask:latest -c team-5
kubectl apply -f manifests/
kubectl rollout status deployment/flask --timeout=120s
kubectl rollout status deployment/db --timeout=120s
kubectl rollout status deployment/nginx --timeout=120s
```

**Expected:** Docker finishes building `week-2-flask:latest`, k3d imports it,
`kubectl apply` creates or configures the manifests, and each rollout reports
success. Flask should be `3/3` ready; db and nginx should each be `1/1`.

Run the Governance Ansible command above again. It installs Prometheus
if needed, runs the checkpoint, and collects post-rebuild evidence.

### 6. Verify the rebuild

Run the checkpoint again:

```bash
bash capstone/cybersecurity-governance/env-checkpoint.sh
```

**Expected:** `Result: 8 passed, 0 failed`, and the app health check returns
HTTP `200`. Review the new evidence folder and compare it with the first run.
Pod names and IP addresses will change.

For the full runbook and troubleshooting steps, see
[capstone/cybersecurity-governance/RUNBOOK.md](capstone/cybersecurity-governance/RUNBOOK.md).

## Questions or Issues

1. Check the troubleshooting notes in the wiki.
2. Consult with your team's System Admin and QA roles.
3. Contact the course instructor if blocked.
