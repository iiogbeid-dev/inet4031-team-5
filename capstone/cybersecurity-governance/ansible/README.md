# Governance automation playbook

`governance-run.yml` automates the repeatable, non-destructive portions of
the Shared VM runbook: cluster creation when missing, building distinct before
and after images, importing/deploying the after image, installing Prometheus
when missing, running the Environment Checkpoint, and collecting scan and
cluster evidence.

## Important course restriction

The cybersecurity-governance runbook says Ansible is **not used on the Team 5
Shared VM**. Run the playbook only on a personal or otherwise authorized VM
where Docker, k3d, and Ansible are available. The required
`governance_ansible_authorized=true` variable is an explicit acknowledgement;
it does not grant permission or override course rules. On the Shared VM, use
the manual commands in `RUNBOOK.md` unless the instructor/VM administrator
explicitly changes that restriction.

The playbook does not provision a VM, install host packages or scanners, clone
the repository, delete a cluster, or apply the presentation cleanup step. Those
operations are either environment-provider responsibilities or intentionally
manual/destructive.

## Run after the cluster is deleted

If only the `team-5` cluster was deleted and the VM, Docker access, tools, and
repository checkout remain:

1. Change to the repository root and verify Docker and k3d are available.
2. Confirm that Ansible is installed and the VM is authorized for Ansible use.
3. Run:

   ```bash
   ansible-playbook \
     capstone/cybersecurity-governance/ansible/governance-run.yml \
     -e governance_ansible_authorized=true
   ```

The playbook creates `team-5` if it is absent, builds the two images, deploys
the application, verifies/installs Prometheus, runs the checkpoint, then runs
the evidence collector. It selects Kubernetes context `k3d-team-5` and refuses
to continue if that is not the active context. It does not delete any existing
cluster. The Prometheus Service and deployment are checked before the
Environment Checkpoint. Evidence collector output is printed even when the
collector reports failures; the playbook then exits unsuccessfully so those
results are not mistaken for a pass.

If the entire VM was destroyed or reset, this playbook cannot recreate the VM
or install its host toolchain. Obtain/rebuild the course VM using the approved
course process, ensure Docker/k3d and the required scanners are installed and
accessible, clone the repository, change into its root, and then follow the
authorized-use procedure above. Do not install system packages on the Shared
VM as a workaround for missing tools.

## What to check afterwards

The playbook prints the collector output and the collector writes a new
timestamped directory under `capstone/cybersecurity-governance/evidence/`.
Review `summary.txt`, both image reports, RBAC and NetworkPolicy outputs, and
any `*.NOT-RUN.txt` files. A non-zero playbook result means a task failed; do
not treat missing or failed scan output as a pass. Update `controls.csv` only
after reviewing the evidence and reconciling its statuses.
