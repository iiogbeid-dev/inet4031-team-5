# Cybersecurity Governance Runbook

This runbook explains how to check, run, troubleshoot, and collect security
evidence from Team 5's pre-provisioned virtual machine running Red Hat
Enterprise Linux (RHEL). The VM is expected to already have the course tools
and services downloaded or installed. Run the commands in a terminal on that
VM, from this repository's root directory; do not run them on your local
workstation.

This runbook is for the course lab, not for production. The workflow uses the
existing shared server and free CLI tools; it does not require paid services
or an additional server.

It covers the Team 5 Shared VM (RHEL) workflow only. Do not use its RHEL
package, k3d, image, port, or Flask ServiceAccount instructions on a Local VM.
For Local VM differences, follow the Local VM notes in
[`docs/README.md`](docs/README.md) and the course guide.

Run routine lab commands as the normal course user; do not run deployment or
evidence commands with `sudo`. Ansible and OpenTofu are not used on the Shared
VM. The one-time Docker group setup below is a host-administration exception
for an authorized VM owner/admin. The Kubernetes manifests contain sample lab
credentials. Do not use this setup with production data or real customer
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

## 2. Connect to the VM and check prerequisites

Log in to the provisioned RHEL VM with your course account, then open a
terminal and change to the repository root: the folder that contains
`manifests/`, `week-2/`, and `capstone/`. If the repository is already on the
VM, use its existing working copy; do not clone a second copy just to run the
scripts. If it is not present, clone it and enter the repository directory:

```bash
git clone https://github.com/iiogbeid-dev/inet4031-team-5.git
cd inet4031-team-5
```

For an existing checkout, change to its actual path before running any
relative paths. For example, if it is under your home directory:

```bash
cd "$HOME/inet4031-team-5"
pwd
test -f week-2/docker-compose.yml &&
  test -f week-5/pq.sh &&
  test -d manifests &&
  test -d capstone/cybersecurity-governance
```

`pwd` should end in `inet4031-team-5`, and the `test` commands should complete
without an error. If your checkout is elsewhere, substitute its actual path.
Do not run the procedures from your home directory unless that is the
repository root.

### 2.1 Install host packages (VM administrator only)

The course Shared VM is normally pre-provisioned. A course user must not run
these system-wide installation commands; if a required tool is missing, ask
the VM/course administrator. The following is for an authorized administrator
preparing a RHEL VM. Confirm the VM's supported RHEL version and architecture
before installing packages.

Docker is the container runtime required by k3d. `kubectl` and `k3d` manage the
local Kubernetes cluster; `git`, `curl`, `wget`, `jq`, and Python support the
repository and evidence workflow:

```bash
sudo dnf install -y dnf-plugins-core git curl wget jq python3 python3-pip
sudo dnf config-manager --add-repo \
  https://download.docker.com/linux/rhel/docker-ce.repo
sudo dnf install -y docker-ce docker-ce-cli containerd.io \
  docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker

sudo tee /etc/yum.repos.d/kubernetes.repo >/dev/null <<'EOF'
[kubernetes]
name=Kubernetes
baseurl=https://pkgs.k8s.io/core:/stable:/v1.35/rpm/
enabled=1
gpgcheck=1
gpgkey=https://pkgs.k8s.io/core:/stable:/v1.35/rpm/repodata/repomd.xml.key
EOF
sudo dnf install -y kubectl

case "$(uname -m)" in
  x86_64) K3D_ARCH=amd64 ;;
  aarch64) K3D_ARCH=arm64 ;;
  *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac
K3D_VERSION=v5.9.0
curl -fL \
  "https://github.com/k3d-io/k3d/releases/download/${K3D_VERSION}/k3d-linux-${K3D_ARCH}" \
  -o /tmp/k3d
sudo install -m 0755 /tmp/k3d /usr/local/bin/k3d
rm /tmp/k3d
```

Run the Checkov setup below as each course user (without `sudo`) from the
repository root:

```bash
python3 -m venv "$HOME/cybersecurity-governance-venv"
"$HOME/cybersecurity-governance-venv/bin/pip" install \
  -r capstone/cybersecurity-governance/requirements.txt
```

The Python virtual environment installs Checkov without modifying system
Python. This setup does not add course users to the `docker` group. That group
grants effectively root-level VM access, so the administrator must follow the
access-control guidance below and grant access only when authorized. Trivy,
gitleaks, and kube-score are separate evidence-scanning tools; use the
course-approved versions/installers for those tools rather than substituting
unverified packages.

The Flask, PostgreSQL, and nginx services are not installed as host packages:
Flask dependencies are installed in the application image by
[`week-2/app/Dockerfile`](../../week-2/app/Dockerfile), and PostgreSQL and
nginx run as Kubernetes workloads from `manifests/`.

After provisioning, verify the host tools and Docker access:

```bash
command -v git docker k3d kubectl jq
"$HOME/cybersecurity-governance-venv/bin/checkov" --version
docker info
```

```bash
cat /etc/redhat-release
pwd
git status --short
command -v git docker k3d kubectl jq trivy gitleaks kube-score
"$HOME/cybersecurity-governance-venv/bin/checkov" --version
docker info
kubectl config current-context
k3d cluster list
```

- Confirm the OS is RHEL and `pwd` is the repository root. If you have not
  already changed directories, use `cd /path/to/inet4031-team-5`, replacing
  the path with the actual location on the VM.
- `git status --short` shows files changed in your working copy. Review these
  before collecting evidence so you know which code and manifests you are
  testing.
- The `command -v` check should locate the installed command-line tools.
  Checkov is expected in the course user's virtual environment shown above.
  `docker info` verifies that Docker is running and accessible to your user;
  k3d needs access to the Docker daemon.
- `kubectl config current-context` tells you which Kubernetes cluster your
  commands will affect. For this runbook it should be `k3d-team-5`.
- `k3d cluster list` shows whether the Team 5 cluster already exists.

Routine lab procedures assume the tools are already installed on the VM. Do
not download or install packages, use system `pip`, or run Ansible or OpenTofu
as a course user. If a required tool is absent or inaccessible, stop and
contact the VM/course administrator. A missing scanner must be reported as not
run, not as a passing check.

If `docker info` reports permission denied for `/var/run/docker.sock`, stop:
k3d cannot inspect or create the cluster until the account has Docker access.
If you own/administer the VM and are authorized to grant your account access,
run this one-time setup as your normal login user:

```bash
getent group docker || sudo groupadd docker
sudo usermod -aG docker "$USER"
```

Log out of the VM completely and log back in so the new group membership
applies. Verify access:

```bash
id -nG
ls -l /var/run/docker.sock
docker info
```

The `docker` group should appear in `id -nG`, and the socket should allow
members of its group to connect. Docker group membership grants effectively
root-level control of the VM; add only trusted accounts. Do not use
`chmod 666` on the socket or run Docker/k3d with `sudo`. If you are not
authorized to change VM access, ask the VM administrator to perform this setup.
Run all remaining lab commands as your normal user.

If `kubectl config current-context` says no context is set, that is a separate
Kubernetes configuration issue and may simply mean this account has not yet
created or selected a Team 5 cluster context. Resolve Docker access first.
Then check `k3d cluster list`. If `team-5` exists but its context is missing,
merge the cluster's kubeconfig and select it:

```bash
k3d kubeconfig merge team-5 --kubeconfig-switch-context
kubectl config current-context
```

If the cluster does not exist, follow [Section 3.1](#31-create-the-cluster-only-if-it-does-not-exist)
only if you are authorized to create it. Do not continue to `kubectl apply` or
run the evidence collector until `docker info` works and the active context is
`k3d-team-5`.

If `kubectl` points to another team's or an unrelated cluster, stop. Do not
apply manifests or run the collector against it. Select the Team 5 context:

```bash
kubectl config use-context k3d-team-5
kubectl config current-context
```

Check available tool versions against
[`TOOL-VERSIONS.txt`](TOOL-VERSIONS.txt) and the capstone guide's Tools
Available section. Version differences are possible; record the versions
actually used for your evidence run.

For the Shared VM, verify the full scanner/tool set without installing
system-wide packages:

```bash
git --version
docker --version
k3d version
kubectl version --client
jq --version
trivy --version
gitleaks version
kube-score version
"$HOME/cybersecurity-governance-venv/bin/checkov" --version
```

If a command is missing, stop and contact the TA or VM administrator. Do not
install Lynis or other host-audit tools on the shared machine. Record the
versions actually used in [`TOOL-VERSIONS.txt`](TOOL-VERSIONS.txt); do not
copy versions from another VM. When you intentionally rebuild the Python
virtual environment, update [`requirements.txt`](requirements.txt) from that
environment only after reviewing the resulting package list.

### 2.2 Confirm course prerequisites and service health

Before collecting audit evidence, confirm that the relevant course controls
and services are in place:

- Week 7: Flask's `flask-app` ServiceAccount, workload SecurityContext, and
  NetworkPolicies are applied.
- Week 6: the Trivy CI workflow and default-branch protection are configured.
- Week 5: Prometheus is running in the `monitoring` namespace.
- Weeks 2 and 3: the Flask app and Team 5 k3d cluster are available.

Run the Shared VM checks from the repository root. Team 5's Compose port is
8085, the k3d application port is 8095, and the Prometheus port-forward is
9095:

```bash
docker compose -f week-2/docker-compose.yml ps
curl -i http://localhost:8085/health
k3d cluster list
kubectl get nodes
kubectl get pods -A
kubectl get networkpolicy -n default
kubectl get serviceaccount flask-app -n default
curl -i http://localhost:8095/health
```

If Compose reports that `week-2/docker-compose.yml` cannot be found, you are
not in the repository root. Change to the directory containing `week-2/`,
`manifests/`, and `capstone/`, then rerun the checks. If the Compose stack is
required for your course checkpoint but is stopped, start it from the
repository root:

```bash
docker compose -f week-2/docker-compose.yml up -d --build
docker compose -f week-2/docker-compose.yml ps
curl -i http://localhost:8085/health
```

Compose is separate from the k3d application. If the Compose stack is not part
of the current VM setup, record that and use the Kubernetes health check as the
application check. If `kubectl get pods -A` shows only `kube-system`, the
cluster is healthy but its application workloads (and likely Week 5
monitoring) have not been deployed. Follow Sections 3.2-3.3 to restore the
application. Complete the course Week 5 monitoring setup before running the
Prometheus check. Fix unhealthy workloads before scanning; scans of a broken
or incomplete deployment are not proof that the intended controls work.

Use these symptoms to distinguish the failures:

- `docker compose` says the Compose file cannot be found, or `./week-5/pq.sh`
  says the file does not exist: the shell is not at the repository root. Change
  directories and rerun the `pwd` and `test -f` checks above.
- `curl` to port `8085` is refused: the Compose stack is not listening. Start
  it with the Compose command above only if that stack is required for your
  course checkpoint.
- Nodes are `Ready`, but `kubectl get pods -A` lists only `kube-system`, or
  `kubectl get serviceaccount flask-app -n default` returns `NotFound`: the
  cluster exists but the application manifests have not been applied. Build
  and import the Flask image, then apply `manifests/` as described in
  Sections 3.2-3.3.
- `curl` to port `8095` returns an empty reply or cannot connect: check that
  the Flask, database, and nginx Deployments are ready and that the `flask`,
  `db`, and `nginx` Services have endpoints (Section 4). A ready k3d node by
  itself does not mean the application is deployed.
- The `monitoring` namespace or `prometheus-server` Service is missing:
  complete the course Week 5 monitoring setup. The `week-5/pq.sh` script only
  queries Prometheus; it does not install or start it.

Check Prometheus in a separate terminal. Keep the port-forward in the
foreground, and stop it with Ctrl+C after the query:

```bash
kubectl get pods -n monitoring
kubectl port-forward -n monitoring svc/prometheus-server 9095:80
```

In another terminal:

```bash
PROM_URL=http://localhost:9095 ./week-5/pq.sh 'up'
```

The query should return a result. If it does not, troubleshoot monitoring
before treating its control evidence as complete.

## 3. Start or rebuild the lab (only when needed)

If the Team 5 cluster and application are already running and your goal is
only to check the application or collect evidence, do not recreate the cluster,
rebuild the image, or reapply manifests. Continue to
[Section 4](#4-check-that-the-application-works) or
[Section 5](#5-collect-security-evidence). Use the setup steps below only when
the cluster or application needs to be started or rebuilt.

### 3.1 Create the cluster only if it does not exist

If `k3d cluster list` already shows `team-5`, do not create another cluster.
If it does not exist, first verify that the current VM user can access Docker,
then create it with the Team 5 settings. The `&&` operators prevent k3d from
running without Docker access and prevent context selection if cluster creation
fails:

```bash
docker info >/dev/null &&
k3d cluster create team-5 --agents 2 --port "8095:80@loadbalancer" \
  --k3s-arg "--disable=traefik@server:0" --subnet 100.97.5.0/24 &&
kubectl config use-context k3d-team-5
```

The command creates a server node and two agent nodes. The port option forwards
VM port `8095` to the cluster's HTTP load balancer on port `80`. Traefik is
disabled because this lab uses its configured nginx ingress/service path. The
subnet reserves the Team 5 cluster's network range.

The `portmapping ... defaulting` message from k3d is informational. If
`docker info` or cluster creation reports permission denied for
`/var/run/docker.sock`, stop and follow the Docker-access instructions in
[Section 2](#2-connect-to-the-vm-and-check-prerequisites); the cluster was not
created, so its `k3d-team-5` context will not exist yet.

Wait for the cluster to answer before continuing:

```bash
kubectl get nodes
```

The nodes should eventually show `Ready`. If the cluster cannot be reached,
check the VM and current context under [Cluster is unavailable](#cluster-is-unavailable).

### 3.2 Build and import the Flask image, if needed

Kubernetes runs container images; it does not build the image from the source
folder. Build the image on the VM, then copy it into the `team-5` cluster so
the cluster can start it. Skip this step if the required image is already
available in the cluster and the Flask Deployment is healthy:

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
workload to become ready. The manifest directory includes the Flask Deployment
and Service, PostgreSQL, nginx, the ServiceAccount/RBAC, and NetworkPolicies.
Before applying, confirm that the checkout has the complete Flask resources
and does not contain the obsolete patch fragment:

```bash
test -f manifests/flask-deployment.yaml
test -f manifests/flask-service.yaml
test ! -e manifests/flask-securitycontext-patch.yaml
```

If any check fails, stop and update the VM checkout with the current
repository changes. Do not bypass Kubernetes validation with `--validate=false`:
the patch fragment is not a Kubernetes object, and disabling validation does
not create the missing Flask Deployment.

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

### 5.4 Complete the audit workflow

Use the following sequence to turn scan output into reviewable audit evidence:

1. **Check the control matrix.** It must contain at least 15 CIS-style
   checkable controls spanning image, repository, Kubernetes workload, RBAC,
   network, and process. Each row needs an ID, description, `Pass`, `Fail`, or
   `Accepted Risk` status, and a real evidence file path. Do not leave a
   placeholder path such as `evidence/README.md` as the sole proof for a
   control.
2. **Write down predictions before testing.** The collector's eight RBAC
   expectations are:

   | Identity | Check | Expected |
   |---|---|---|
   | `system:serviceaccount:default:flask-app` | `get configmaps` | `yes` |
   | `system:serviceaccount:default:flask-app` | `list configmaps` | `yes` |
   | `system:serviceaccount:default:flask-app` | `get secrets` | `no` |
   | `system:serviceaccount:default:flask-app` | `get pods` | `no` |
   | `system:serviceaccount:default:flask-app` | `create configmaps` | `no` |
   | `system:serviceaccount:default:default` | `get configmaps` | `no` |
   | `system:serviceaccount:default:default` | `get secrets` | `no` |
   | `system:serviceaccount:default:default` | `get pods` | `no` |

   Compare each prediction with `rbac-checks.txt`. A mismatch is a result to
   investigate, not a pass. The two negative network tests must also be
   predicted: a non-Flask pod in `default` and a pod in another namespace
   should both resolve the database Service but fail to connect to
   `db.default.svc.cluster.local:5432`. The Flask-to-database positive control
   must succeed, otherwise the negative tests are inconclusive.
3. **Compare image scans.** Open `trivy-image-before.json` and
   `trivy-image-after.json` in the same evidence directory. Count HIGH and
   CRITICAL findings without filtering out unfixed findings:

   ```bash
   EVIDENCE_DIR=capstone/cybersecurity-governance/evidence/<UTC-timestamp>
   jq '[.Results[]?.Vulnerabilities[]? | select(.Severity == "HIGH" or .Severity == "CRITICAL")] | length' \
     "$EVIDENCE_DIR/trivy-image-before.json"
   jq '[.Results[]?.Vulnerabilities[]? | select(.Severity == "HIGH" or .Severity == "CRITICAL")] | length' \
     "$EVIDENCE_DIR/trivy-image-after.json"
   ```

   Replace the placeholder with the folder created by this run. Reduce the
   HIGH/CRITICAL count by at least one when a reasonable fix exists, rebuild
   and scan a distinct candidate tag, or document why no finding could be
   fixed.
   Record every remaining CRITICAL finding in [`risk-register.md`](risk-register.md).
   A candidate-only scan does not prove that the candidate is deployed.
4. **Review secrets and configuration findings.** The collector runs
   redacted gitleaks against the full Git history, Trivy against the tracked
   Kubernetes manifests, Checkov against the manifests, and kube-score against
   live workloads when available. The final gitleaks review must have zero
   unresolved findings. Rotate a real exposed credential; removing it from
   the latest file is not sufficient. Document false positives without copying
   secret values. Triage HIGH/CRITICAL image findings and configuration
   findings as fixed, accepted with an owner and rationale, or confirmed false
   positives.
5. **Verify governance files.** Maintain at least eight scored risks in
   [`risk-register.md`](risk-register.md), with likelihood and impact each
   from 1 to 5, score equal to their product, a Harborlight role as owner, and
   treatment/status. Keep three one-page policies under
   [`policies/`](policies/) (access control, network security, and
   vulnerability/secrets handling are present). Each policy should state
   purpose/scope, rules, owner and responsibilities, how controls verify
   compliance, exceptions, and a review date. Connect its rules to control IDs
   and evidence paths.
6. **Time and inspect the repeatable run.** With `CYBER_IMAGE_BEFORE` set to
   the recorded pre-remediation tag, run the collector from the repository
   root and capture the shell timing output:

   ```bash
   set -o pipefail
   { time ./capstone/cybersecurity-governance/collect-evidence.sh; } 2>&1 \
     | tee /tmp/cyber-evidence-run.log
   ```

   The collector writes its own elapsed seconds and five-minute result in
   `summary.txt`. After the run, copy the timing log into that run's directory:

   ```bash
   cp /tmp/cyber-evidence-run.log \
     capstone/cybersecurity-governance/evidence/<UTC-timestamp>/timing.txt
   ```

   Replace the placeholder with the new directory named by the collector.
   Check the exit status, every `NOT RUN` entry, and cleanup results. A new
   timestamped folder under five minutes is required, but a successful run
   alone does not mean every control passed.
7. **Finalize evidence.** Update each matrix row only after checking its
   evidence from this run. Keep the full-history gitleaks report redacted, link
   each control to its specific output file, and ensure the risk register and
   policies agree with the findings. Include CI/branch-protection evidence for
   the process control; the collector does not verify GitHub rulesets or
   pull-request checks. From the repository root, inspect the ruleset and a
   reviewed pull request with GitHub CLI:

   ```bash
   gh auth status
   gh api repos/iiogbeid-dev/inet4031-team-5/rulesets \
     --jq '.[] | "\(.id) \(.name) \(.enforcement)"'
   gh pr checks <reviewed-PR-number>
   ```

   Save the relevant output in the evidence directory and confirm the PR checks
   passed and the default-branch ruleset is enforced. Never commit unredacted
   secrets or raw output that may contain secret values.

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
