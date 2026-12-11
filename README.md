# INET 4031: Team 5 Repository

This is the semester-long repository for our team's INET 4031 Systems Administration
project: an incident-tracking application built and operated across nine weeks,
moving from Docker Compose through Kubernetes, Infrastructure as Code, CI/CD,
observability, security hardening, and backup/recovery.

**The full in-depth lab instructions for every week are in the "Wiki" tab of each week's lab repository.**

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

## Cybersecurity Governance Demonstration

Use this sequence to present what the team built: a hardened Kubernetes
application, least-privilege access, network isolation, Prometheus monitoring,
and repeatable security evidence. The presentation plan uses a personal/local
VM for the cluster delete-and-rebuild demonstration; use evidence collected
earlier on the Shared VM to show the work completed there.

Explain the work as you demonstrate it:

- The Flask image was remediated by upgrading OS packages; the before/after
  Trivy scans show the measured result and any remaining findings.
- The Flask workload runs with a non-root identity, a read-only root
  filesystem, no privilege escalation, and dropped Linux capabilities.
- A dedicated ServiceAccount and narrowly scoped RBAC limit Kubernetes API
  access, while NetworkPolicies deny unapproved network traffic.
- Prometheus, the control matrix, three security policies, risk register, and
  timestamped evidence make the controls observable and reviewable.

> **Safety:** Do not run Ansible or OpenTofu on the Team 5 Shared VM. Do not
> delete a cluster on the Shared VM or another team's environment. Only delete
> `team-5` on the isolated VM prepared for this demonstration. Never use
> `k3d cluster delete --all`.

See the
[`governance runbook`](capstone/cybersecurity-governance/RUNBOOK.md)
for full preflight and troubleshooting instructions.

### 1. Prepare the demo environment

Before presenting, use a Linux VM with Docker, k3d, kubectl, Helm, Git, and
the evidence tools (Trivy, gitleaks, jq, kube-score, and Checkov). Confirm
ports `8095` and `9095` are available. From the repository root:

```bash
docker info
kubectl config current-context
kubectl get nodes
```

The context must be `k3d-team-5`, and the nodes must be `Ready`. If the cluster
is not running, prepare the environment by following the
[`governance runbook`](capstone/cybersecurity-governance/RUNBOOK.md) before the
audience arrives. Do not start the delete-and-rebuild demonstration unless the
Team 5 cluster is already ready. Never continue with cluster-changing commands
if the context is not Team 5's.

### 2. Show the Environment Checkpoint

Run the read-only checkpoint and show its PASS/FAIL results:

```bash
bash capstone/cybersecurity-governance/env-checkpoint.sh
```

It checks the Kubernetes context and cluster, nodes, application rollouts,
Prometheus pods, NetworkPolicies, the Flask ServiceAccount, and the app health
endpoint. The report is saved under
`capstone/cybersecurity-governance/evidence/`. Explain any failures rather
than presenting them as passes.

### 3. Demonstrate the application and monitoring

Show the application workloads, policies, and health endpoint:

```bash
kubectl get deployments,services,pods -n default -o wide
kubectl get networkpolicy -n default
curl -i http://localhost:8095/health
```

In a second terminal, show Prometheus is scraping metrics. Leave the first
command running while you run the query:

```bash
kubectl port-forward -n monitoring svc/prometheus-server 9095:80
```

```bash
PROM_URL=http://localhost:9095 ./week-5/pq.sh 'up'
```

Stop the port-forward with Ctrl+C when finished.

### 4. Show the security controls and evidence

Point out the live Flask security settings, dedicated ServiceAccount,
least-privilege RBAC, and NetworkPolicies:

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

To generate a fresh before/after image comparison and live-cluster evidence,
build the baseline image from Git history, then run the collector:

```bash
git show 9ebf6eb:week-2/app/Dockerfile > /tmp/Dockerfile.before
docker build --network host -f /tmp/Dockerfile.before \
  -t week-2-flask:before week-2/app
export CYBER_IMAGE_BEFORE=week-2-flask:before
unset CYBER_IMAGE_AFTER
./capstone/cybersecurity-governance/collect-evidence.sh
```

Show the new timestamped evidence directory's `summary.txt`, image reports,
RBAC checks, and NetworkPolicy test results. Trace at least one control in
[`controls.csv`](capstone/cybersecurity-governance/controls.csv)
to its evidence file, then explain one risk from
[`risk-register.md`](capstone/cybersecurity-governance/risk-register.md).
The collector can report failures or tools that did not run; a successful
command is not proof that there were no findings. Do not expose Kubernetes
Secret values or share unreviewed scanner reports.

### 5. Demonstrate rebuilding from GitHub

Do this only on the isolated presentation VM. Deleting the cluster removes its
workloads, database data, and Prometheus history. First verify the context,
then delete only the Team 5 cluster:

```bash
kubectl config current-context
k3d cluster delete team-5
k3d cluster list
```

Clone a fresh checkout and recreate the cluster from the repository. If the
repository is private, sign in with an account that has access before cloning.

```bash
cd ~
git clone https://github.com/iiogbeid-dev/inet4031-team-5.git inet4031-team-5-demo
cd inet4031-team-5-demo
```

From the new checkout, recreate the cluster:
```bash
docker info
k3d cluster create team-5 --agents 2 --port "8095:80@loadbalancer" \
  --k3s-arg "--disable=traefik@server:0" --subnet 100.97.5.0/24
kubectl config use-context k3d-team-5
kubectl get nodes
```

Wait until all nodes are `Ready`, then build and deploy the application:

```bash
docker build --network host -t week-2-flask:latest week-2/app
k3d image import week-2-flask:latest -c team-5
kubectl apply -f manifests/
kubectl rollout status deployment/flask --timeout=120s
kubectl rollout status deployment/db --timeout=120s
kubectl rollout status deployment/nginx --timeout=120s
```

Check whether Prometheus is already present:

```bash
kubectl get pods,services -n monitoring
```

Only if the `prometheus-server` Service is missing, install the project's
chart from the repository root and wait for it to be ready:

```bash
helm repo add prometheus-community \
  https://prometheus-community.github.io/helm-charts --force-update
helm repo update
helm upgrade --install prometheus prometheus-community/prometheus \
  --namespace monitoring --create-namespace --version 29.35.0 \
  --values week-5/prometheus-values.yaml --wait --timeout 10m
kubectl rollout status deployment/prometheus-server -n monitoring \
  --timeout=300s
```

### 6. Verify the rebuild and close the demonstration

Run the same checkpoint and health check against the fresh environment:

```bash
bash capstone/cybersecurity-governance/env-checkpoint.sh
curl -i http://localhost:8095/health
```

Repeat the before-image build and evidence-collector steps from Step 4. Show
that a new evidence directory was created and compare its findings with the
earlier run. Pod names, IPs, and timestamps will differ after rebuilding.
Review the controls and evidence accurately; update `controls.csv` only after
the new results have been reviewed.

If the demo VM should be returned to a clean state, verify the context one
last time and delete only `team-5`:

```bash
kubectl config current-context
k3d cluster delete team-5
```

For the detailed runbook, recovery steps, and evidence descriptions, see
[`capstone/cybersecurity-governance/RUNBOOK.md`](capstone/cybersecurity-governance/RUNBOOK.md).

## Questions or Issues

1. Check the troubleshooting notes in the wiki.
2. Consult with your team's System Admin and QA roles.
3. Contact the course instructor if blocked.
