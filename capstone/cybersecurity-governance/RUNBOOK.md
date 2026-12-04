# Cybersecurity Governance Runbook

This runbook explains how to start, check, troubleshoot, and collect security
evidence for Team 5's Shared VM (RHEL) and its `team-5` k3d cluster. It is
written for the course lab, not for production.

Run commands as the normal course user. Do not use `sudo`, Ansible, or OpenTofu
on the Shared VM for these procedures. The Kubernetes manifests contain sample
lab credentials. Do not use this setup with production data or real customer
credentials.

## 1. In plain language: what is running?

The application has three main parts:

1. **nginx** receives requests from your browser or `curl` on the Team 5 VM
   port (normally `8095`).
2. **Flask** runs the web application. nginx sends application requests to it.
3. **PostgreSQL** stores application data. Flask connects to the database.

These parts run as Kubernetes workloads inside a local `k3d` cluster. `k3d`
creates a Kubernetes cluster using Docker containers on the VM. `kubectl` is
the command-line tool that sends instructions to that cluster.

The security manifests add guardrails around the application:

- **NetworkPolicies** restrict which pods can talk to which other pods.
  `default-deny` blocks traffic unless a more specific policy allows it.
- **RBAC** controls what a Kubernetes identity is allowed to do. Flask uses a
  dedicated `flask-app` ServiceAccount rather than the general default identity.
- **Container security settings** make Flask run as a non-root user, limit
  Linux capabilities, prevent privilege escalation, and use a read-only root
  filesystem.

The evidence collector checks the live cluster and scans images, manifests,
and Git history. It records reports; it does not fix issues or deploy a new
application image for you.

## 2. Before you start

Run the following from the repository root. The repository root is the folder
that contains `manifests/`, `week-2/`, and `capstone/`.

```bash
pwd
git status --short
kubectl config current-context
k3d cluster list
```

- `pwd` should end with `inet4031-team-5`.
- `git status --short` shows files changed in your working copy. Review these
  before collecting evidence so you know which code and manifests you are
  testing.
- `kubectl config current-context` tells you which Kubernetes cluster your
  commands will affect. For this runbook it should be `k3d-team-5`.
- `k3d cluster list` shows whether the Team 5 cluster already exists.

If `kubectl` points to another team's or an unrelated cluster, stop. Do not
apply manifests or run the collector against it. Select the Team 5 context:

```bash
kubectl config use-context k3d-team-5
kubectl config current-context
```

Check tool versions against [`TOOL-VERSIONS.txt`](TOOL-VERSIONS.txt) and the
capstone guide's Tools Available section. Trivy, gitleaks, kube-score, Checkov,
jq, kubectl, Docker, and k3d are expected on the course VM. Install Checkov
only in the documented user virtualenv; never use system pip. If a scanner
is missing or cannot run, record that it was not run; do not report a pass.

## 3. Start or rebuild the lab

### 3.1 Create the cluster only if it does not exist

If `k3d cluster list` already shows `team-5`, do not create another cluster.
If it does not exist, create it with the Team 5 settings:

```bash
k3d cluster create team-5 --agents 2 --port "8095:80@loadbalancer" \
  --k3s-arg "--disable=traefik@server:0" --subnet 100.97.5.0/24
kubectl config use-context k3d-team-5
```

The command creates a server node and two agent nodes. The port option forwards
VM port `8095` to the cluster's HTTP load balancer on port `80`. Traefik is
disabled because this lab uses its configured nginx ingress/service path. The
subnet reserves the Team 5 cluster's network range.

Wait for the cluster to answer before continuing:

```bash
kubectl get nodes
```

The nodes should eventually show `Ready`. If the cluster cannot be reached,
check the VM and current context under [Cluster is unavailable](#cluster-is-unavailable).

### 3.2 Build and import the Flask image

Kubernetes runs container images; it does not build the image from the source
folder. Build the image on the VM, then copy it into the `team-5` cluster so
the cluster can start it:

```bash
docker build --network host -t week-2-flask:latest week-2/app
k3d image import week-2-flask:latest -c team-5
```

Use the same image tag that the Flask Deployment expects. Check the current
tag with:

```bash
kubectl get deployment flask -n default \
  -o 'jsonpath={.spec.template.spec.containers[0].image}{"\n"}'
```

If the existing deployment already uses a team-specific tag, build and import
that same tag instead of `week-2-flask:latest`. Do not replace an image tag
while relying on running pods to retain the old image; use a distinct tag when
you need to compare a candidate with the running version.

### 3.3 Apply the Kubernetes configuration

From the repository root, apply the manifests and wait for each application
workload to become ready:

```bash
kubectl apply -f manifests/
kubectl rollout status deployment/flask --timeout=120s
kubectl rollout status deployment/db --timeout=120s
kubectl rollout status deployment/nginx --timeout=120s
kubectl get nodes
kubectl get pods -A
```

`kubectl apply` creates resources that are missing and updates resources whose
YAML differs from the cluster. A rollout is Kubernetes replacing or starting
pods to match a Deployment. A successful `rollout status` means Kubernetes
reports the requested number of pods ready; it does not prove that every
security control passed. `kubectl get pods -A` lists pods in all namespaces;
look for `Running` and `Ready` status, and investigate `Pending`,
`ImagePullBackOff`, or repeated restarts.

## 4. Check that the application works

First inspect the main objects:

```bash
kubectl get deployments,services,pods -n default -o wide
kubectl get networkpolicy -n default
kubectl get endpoints flask db nginx
```

Deployments describe the desired application replicas, Services provide stable
network names for them, and Endpoints show whether ready pods are behind each
Service. If an endpoint is empty, the corresponding pod may not be ready or
the Service selector may not match the pod labels.

Test the HTTP health endpoint from the VM:

```bash
curl -i http://localhost:8095/health
```

`curl` sends a request to the VM's forwarded port. A successful HTTP response
shows the endpoint answered; `-i` also prints the HTTP status line and headers.
If the command cannot connect, check the cluster port mapping and workload
readiness. The check assumes the cluster was created with the port mapping
above. If the course VM assigns Team 5 a different port, use the port recorded
by the VM administrator.

You can inspect recent application logs without printing Kubernetes Secret
values:

```bash
kubectl logs deployment/flask --tail=50
kubectl logs deployment/db --tail=50
kubectl rollout status deployment/flask --timeout=120s
kubectl rollout status deployment/db --timeout=120s
```

Never use `kubectl get secret -o yaml` in evidence or terminal recordings.
That command can print credentials.

## 5. Collect security evidence

### 5.1 Understand the before and after images

The image scan compares two image tags:

- **Before image**: the recorded image from before remediation. The collector
  requires this as `CYBER_IMAGE_BEFORE`.
- **After image**: by default, the image tag currently configured on the live
  Flask Deployment.
- **Candidate image**: an image built for testing but not yet deployed. To scan
  one, set `CYBER_IMAGE_AFTER` to its tag. A candidate scan only proves that
  image was scanned; it does not prove that the candidate is running.

Use the exact tags that were built/imported or recorded. Do not guess the
baseline tag. If you did not record the before image, state that the comparison
cannot be made rather than inventing a baseline.

For example, set the before tag and run the collector:

```bash
export CYBER_IMAGE_BEFORE='week-2-flask:<recorded-before-tag>'
./capstone/cybersecurity-governance/collect-evidence.sh
```

Replace `<recorded-before-tag>` with the real tag; the angle-bracketed text is
an instruction placeholder, not a literal tag. `export` makes the variable
available to the collector running in this terminal. It remains set in this
terminal until you close it or change it.

To compare a candidate image that has not been deployed:

```bash
export CYBER_IMAGE_AFTER='week-2-flask:<candidate-tag>'
./capstone/cybersecurity-governance/collect-evidence.sh
```

The authoring run used the existing `week-2-flask:latest` image as the before
image and a separately built `week-2-flask:cybersecurity-after-20261119`
candidate as the after image. That candidate has not been rolled out to the
cluster. Do not treat that example as evidence from a later run.

### 5.2 What the collector does

The collector creates a new folder at
`capstone/cybersecurity-governance/evidence/<UTC timestamp>/`. It never
overwrites a previous run. In broad terms, it:

1. Records the repository commit, working-tree changes, Kubernetes context,
   and time so reviewers know what was checked.
2. Reads the live node, Deployment, NetworkPolicy, Flask security-context, and
   ServiceAccount settings from Kubernetes.
3. Runs Trivy against the before image, after image, and tracked Kubernetes
   manifests.
4. Runs gitleaks on the repository's full Git history with redaction, and
   checks Kubernetes configuration with Checkov and kube-score when those
   tools are available.
5. Checks eight expected Kubernetes authorization answers using
   `kubectl auth can-i`.
6. Runs two database network tests. A Flask pod first proves that the allowed
   Flask-to-database path works. Then temporary, resource-limited test pods
   check that another pod in `default` and a pod in a separate namespace
   cannot connect to PostgreSQL on TCP port `5432`. The tests also check DNS,
   so a DNS failure is not mistakenly counted as a network block.
7. Removes the temporary pods and test namespace, then writes a summary.

The collector does not install missing tools, repair findings, deploy an image,
or change the control matrix for you. It has a five-minute target and reports
an error if required checks fail, tools/inputs are missing, or cleanup fails.

### 5.3 Read the results

Start with the newest evidence folder and open `summary.txt`. It says which
checks completed, failed, or were not run. Then inspect the detailed report
named beside each summary entry. Common files include:

- `metadata.txt` — commit, working-tree status, context, and run time.
- `image-targets.txt` — before and after image tags, including whether the
  after image was only a candidate.
- `cluster-nodes.txt`, `application-deployments.txt`, and
  `network-policies.txt` — live cluster state.
- `trivy-image-before.json`, `trivy-image-after.json`, and
  `trivy-manifests.json` — Trivy scan details.
- `checkov-manifests-summary.json` — counts and failed check IDs only; raw
  Checkov output is removed because it may contain manifest snippets.
- `gitleaks-report.json` and `gitleaks.log` — secret-scan report and command
  details. The report is requested with redaction.
- `rbac-checks.txt` — expected versus actual access decisions.
- `netpol-tests.txt`, `netpol-default-namespace.txt`, and
  `netpol-other-namespace.txt` — the database connectivity checks.
- `cleanup.txt` — temporary-resource cleanup details, if any.

A non-zero collector exit code means something needs review; it does not
automatically mean a vulnerability was found. For example, an unavailable
scanner is **not run**, a scanner can return a non-zero code because it found
issues, and a Kubernetes query can fail because the cluster/context is wrong.
Read the report and log to distinguish these cases.

Likewise, a successful scanner command does not always mean there are no
findings. Trivy is invoked with `--exit-code 0`, so vulnerability findings
must be read from its JSON report. Review the counts, severity, package, and
available fix information; document which findings are fixed, accepted, or
still need work. Checkov and gitleaks may use a non-zero exit code to indicate
findings.

Gitleaks scans Git history, not just the current files. If it confirms a
credential was exposed, rotate/revoke that credential; deleting it from the
latest file is not enough. Do not commit any report containing unredacted
values.

Only update [`controls.csv`](controls.csv) after reviewing the report and
confirming its result matches the control's expected value. Keep the evidence
path and control status accurate. A missing report, unrun scanner, or
candidate-only scan is not proof that the control passed. The collector
records evidence but does not automatically change the control matrix or risk
register.

## 6. Routine checks

Run these checks after changes to manifests, images, RBAC, or NetworkPolicies,
and before the final presentation:

```bash
kubectl config current-context
kubectl get nodes
kubectl get pods -A
kubectl get networkpolicy -n default
kubectl auth can-i get secrets \
  --as=system:serviceaccount:default:flask-app -n default
git status --short
```

The context must be `k3d-team-5`. The Flask identity should not be able to read
Secrets; the last Kubernetes command should print `no`. If it prints `yes`,
or an error instead of `no`, investigate the Role/RoleBinding and the
identity/permissions used for impersonation. Do not assume an error means
access is safely denied.

Use only this team's cluster and image. Run the full evidence collector after
security-relevant changes; a quick routine check is not a replacement for the
recorded scan and control review.

## 7. Recovery

### A workload is not ready

Check the Deployment, pods, and recent application output:

```bash
kubectl describe deployment flask
kubectl get pods -n default -o wide
kubectl describe pod <flask-pod-name> -n default
kubectl logs deployment/flask --tail=100
```

Replace `<flask-pod-name>` with the actual pod name from `kubectl get pods`.
Look at the Events section at the bottom of `describe`: it often explains an
image pull, scheduling, or readiness failure. Confirm that the image tag in
the Deployment exists locally and was imported into `team-5`. Rebuild from
`week-2/app`, import the intended tag, and re-apply the reviewed manifest. Do
not delete the database PVC to troubleshoot app availability.

### Network access is broken

Inspect the rules and labels before editing anything:

```bash
kubectl get networkpolicy -n default -o yaml
kubectl get pods -n default --show-labels
kubectl get endpoints db flask nginx
```

NetworkPolicies select pods by labels. A policy with the right rule but a
selector that matches no pods will not protect the intended workload. Restore
only the reviewed, narrow application paths from the manifests. Do not remove
`default-deny-ingress` or add an allow-all rule as a shortcut. After the fix,
run the evidence collector and confirm the allowed Flask-to-database
connection succeeds while both negative probes remain blocked.

### A manifest change broke the deployment

Use the reviewed version from the current branch/PR and re-apply only the
specific manifest after checking its diff:

```bash
git diff -- manifests/
kubectl apply -f manifests/<reviewed-file>.yaml
kubectl rollout status deployment/flask --timeout=120s
```

Replace `<reviewed-file>.yaml` with the actual manifest filename. For an
application rollback, inspect revisions first:

```bash
kubectl rollout history deployment/flask
kubectl rollout undo deployment/flask
kubectl rollout status deployment/flask --timeout=120s
```

The undo command changes the live Deployment to a previous revision; it does
not undo unrelated manifest changes. Re-apply only files involved after
review. Avoid applying an old directory snapshot that could revert unrelated
resources. Preserve the DB PersistentVolumeClaim (PVC) and its volume data.

### Cluster is unavailable

Check the cluster, context, and course VM before changing anything:

```bash
k3d cluster list
kubectl config current-context
kubectl get nodes
```

If the Team 5 cluster must be recreated, use the exact cluster command in
[Section 3.1](#31-create-the-cluster-only-if-it-does-not-exist), then rebuild
and import the image and apply `manifests/`. Recreating a cluster does not
restore persistent database contents or Prometheus history. Restore data only
through the course's approved backup process.

## 8. Clean rebuild and evidence integrity

The clean-VM rebuild has not yet been performed as of the authoring run. Follow
the course [REBUILD instructions](https://github.com/INET4031-Labs/inet4031-capstone-guide/blob/main/REBUILD.md)
on the scheduled Team 5 queue VM, log every unmentioned step in
[`REBUILD-GAPS.md`](REBUILD-GAPS.md), and replace the recorded tool versions
with those actually used.

Do not claim proof-of-life until a fresh evidence directory is produced and
its results are checked against [`controls.csv`](controls.csv). Preserve the
commit/context metadata and review all reports before sharing or committing
them. Keep secrets out of terminal recordings and committed evidence.
