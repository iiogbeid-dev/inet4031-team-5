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

## Governance Demo

Use the steps below for the presentation. Do the delete-and-rebuild portion on
the team's local demo VM, not the Shared VM. The Shared VM is where we did the
course work; use its saved evidence to talk through those results.

**Do not run Ansible or OpenTofu on the Shared VM.** Only delete the `team-5`
cluster on the local demo VM. Never use `k3d cluster delete --all`.

### Before the demo

Run the commands from the repository root. The VM needs Docker, k3d, kubectl,
Helm, Ansible, Python 3, and the scanners listed in the
[governance runbook](capstone/cybersecurity-governance/RUNBOOK.md).

```bash
docker info
kubectl config current-context
kubectl get nodes
```

The context should be `k3d-team-5` and the nodes should be `Ready`. If they
aren't, fix the environment before presenting.

### 1. Check the environment

```bash
bash capstone/cybersecurity-governance/env-checkpoint.sh
```

Show the PASS/FAIL results. The report is saved under
`capstone/cybersecurity-governance/evidence/`.

### 2. Show the app and Prometheus

```bash
kubectl get deployments,services,pods -n default -o wide
curl -i http://localhost:8095/health
```

In another terminal, run:

```bash
kubectl port-forward -n monitoring svc/prometheus-server 9095:80
```

Then query Prometheus:

```bash
PROM_URL=http://localhost:9095 ./week-5/pq.sh 'up'
```

Stop the port-forward with Ctrl+C.

### 3. Show the security work and collect evidence

Show the Flask security settings, ServiceAccount, RBAC, and NetworkPolicies:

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

Before deleting the environment, run the Governance Ansible playbook from the
repository root on the local demo VM. It builds the before/after images,
applies the manifests, checks Prometheus, runs the checkpoint, and collects
evidence. The playbook changes the cluster.

```bash
ansible-playbook --syntax-check \
  capstone/cybersecurity-governance/ansible/governance-run.yml
ansible-playbook \
  capstone/cybersecurity-governance/ansible/governance-run.yml \
  -e governance_ansible_authorized=true
```

Review the collector output and the new timestamped folder under
`capstone/cybersecurity-governance/evidence/`. Show the before/after Trivy
reports, a control from
[`controls.csv`](capstone/cybersecurity-governance/controls.csv), and a risk
from [`risk-register.md`](capstone/cybersecurity-governance/risk-register.md).
If a scan or check failed, say so; don't present it as a pass.

### 4. Delete and rebuild the cluster

This removes the app, database data, and Prometheus history. Check the context
before deleting anything:

```bash
kubectl config current-context
k3d cluster delete team-5
```

Clone a fresh copy of the repository. Sign in first if GitHub requires it:

```bash
cd ~
git clone https://github.com/iiogbeid-dev/inet4031-team-5.git inet4031-team-5-demo
cd inet4031-team-5-demo
```

Create the cluster, then wait for the nodes to become `Ready`:

```bash
docker info
k3d cluster create team-5 --agents 2 --port "8095:80@loadbalancer" \
  --k3s-arg "--disable=traefik@server:0" --subnet 100.97.5.0/24
kubectl config use-context k3d-team-5
kubectl get nodes
```

Build the Flask image and deploy the app:

```bash
docker build --network host -t week-2-flask:latest week-2/app
k3d image import week-2-flask:latest -c team-5
kubectl apply -f manifests/
kubectl rollout status deployment/flask --timeout=120s
kubectl rollout status deployment/db --timeout=120s
kubectl rollout status deployment/nginx --timeout=120s
```

Install Prometheus only if `prometheus-server` is missing. See
[`RUNBOOK.md`](capstone/cybersecurity-governance/RUNBOOK.md) for the Helm
command.

### 5. Check the rebuild

From the fresh checkout, run the same checkpoint and Governance Ansible
playbook as above. Review the new evidence folder and compare it with the
first run. Pod names and IP addresses will be different.

If you need to leave the demo VM clean, check the context and delete only the
Team 5 cluster:

```bash
kubectl config current-context
k3d cluster delete team-5
```

For troubleshooting and the full rebuild instructions, see the
[governance runbook](capstone/cybersecurity-governance/RUNBOOK.md).

## Questions or Issues

1. Check the troubleshooting notes in the wiki.
2. Consult with your team's System Admin and QA roles.
3. Contact the course instructor if blocked.
