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

## Run the Governance Playbook

The Ansible playbook rebuilds Team 5's local k3d application environment,
installs Prometheus if needed, runs the Environment Checkpoint, and collects
security evidence. It changes the cluster and Docker images on the machine
where you run it; it does not provision a VM or delete an existing cluster.

> **Do not run this playbook on the Team 5 Shared VM.** Course instructions
> prohibit Ansible there. Use a personal Linux VM or another host where the
> instructor or administrator has explicitly authorized Ansible. Setting the
> authorization flag below is only an acknowledgement; it does not grant
> permission.

### 1. Prepare an authorized Linux host

Install and make available on your `PATH`:

- Git and Ansible (`ansible-playbook`)
- Docker, with the Docker daemon running and your account allowed to use it
- k3d, kubectl, and Helm
- Trivy, gitleaks, jq, and kube-score
- Python 3 with its `venv` and `pip` support (the playbook installs Checkov
  into a virtual environment if it is missing)

Use the installation instructions for your Linux distribution and each tool.
Do not install packages on the Shared VM as a workaround. Make sure ports
`8095` and the k3d subnet `100.97.5.0/24` are available.

### 2. Get the complete repository

Clone the repository so the Git history needed to build the pre-remediation
image is available. If you already have a full checkout, update it and change
to its root instead.

```bash
git clone https://github.com/iiogbeid-dev/inet4031-team-5.git
cd inet4031-team-5
```

### 3. Check prerequisites

Run these checks from the repository root. Stop and resolve any missing tool
or Docker access issue before continuing.

```bash
for tool in git ansible-playbook docker k3d kubectl helm trivy gitleaks jq kube-score python3; do
  command -v "$tool" || exit 1
done

docker info
git show 9ebf6eb:week-2/app/Dockerfile
```

### 4. Validate and run the playbook

First perform a syntax check; this does not change the cluster. Then run the
playbook only after confirming that this host is authorized:

```bash
ansible-playbook --syntax-check \
  capstone/cybersecurity-governance/ansible/governance-run.yml

ansible-playbook \
  capstone/cybersecurity-governance/ansible/governance-run.yml \
  -e governance_ansible_authorized=true
```

The playbook creates the `team-5` k3d cluster if it is missing, builds the
before and after Flask images, deploys the application, ensures Prometheus is
ready, runs the Environment Checkpoint, and runs the evidence collector. It
selects `k3d-team-5` and stops if it cannot verify that context. Do not run
other cluster-changing commands against a different team's cluster.

### 5. Review the results

The Environment Checkpoint saves a timestamped report under
`capstone/cybersecurity-governance/evidence/`. The evidence collector creates
its own timestamped subdirectory there and prints its summary in the Ansible
output. Review the summary, scan reports, NetworkPolicy and RBAC results, and
any `*.NOT-RUN.txt` files. A non-zero playbook result means a task or check
failed; do not record missing scans as passing. Review evidence before sharing
or committing it, and update `controls.csv` only after reconciling the results.
See the
[`governance automation README`](capstone/cybersecurity-governance/ansible/README.md)
and the
[`governance runbook`](capstone/cybersecurity-governance/RUNBOOK.md)
for troubleshooting and more detail.

## Manual Governance Workflow on the Shared VM

The final-sprint governance materials are in
[`capstone/cybersecurity-governance/`](capstone/cybersecurity-governance/).
These manual instructions target Team 5's Shared VM (RHEL) and use only this
team's cluster and ports. Do not use them against another team's cluster.

1. Run these steps in a terminal on Team 5's pre-provisioned RHEL Shared VM.
   Use the existing repository checkout if present; otherwise clone this
   repository on the VM. Verify `git`, `docker`, `k3d`, `kubectl`, `jq`, Trivy,
   gitleaks, kube-score, and the Checkov virtualenv are available. See
   [`RUNBOOK.md`](capstone/cybersecurity-governance/RUNBOOK.md) for the VM
   preflight and
   [`TOOL-VERSIONS.txt`](capstone/cybersecurity-governance/TOOL-VERSIONS.txt)
   for versions recorded during authoring. The course tools are expected to be
   pre-installed; do not install packages system-wide on the Shared VM.
2. If the `team-5` cluster is not already present, create it (no sudo):

   ```bash
   k3d cluster create team-5 --agents 2 --port "8095:80@loadbalancer" \
     --k3s-arg "--disable=traefik@server:0" --subnet 100.97.5.0/24
   ```

3. Build and import the Flask image, then apply the committed app manifests:

   ```bash
   docker build --network host -t week-2-flask:latest week-2/app
   k3d image import week-2-flask:latest -c team-5
   kubectl apply -f manifests/
   kubectl rollout status deployment/flask --timeout=120s
   kubectl rollout status deployment/db --timeout=120s
   kubectl rollout status deployment/nginx --timeout=120s
   ```

   The manifest secrets contain lab credentials. This stack is for the course
   environment only; do not connect it to production data or reuse those
   credentials. Do not run Ansible or OpenTofu on the Shared VM.
4. Follow
   [`capstone/cybersecurity-governance/RUNBOOK.md`](capstone/cybersecurity-governance/RUNBOOK.md)
   to check the app, collect evidence, and recover from common failures. The
   evidence collector writes a new timestamped directory under
   `capstone/cybersecurity-governance/evidence/`; it exits non-zero if required
   scanners, cluster checks, or the before-image input are missing.

## Questions or Issues

1. Check the troubleshooting notes in the wiki.
2. Consult with your team's System Admin and QA roles.
3. Contact the course instructor if blocked.
