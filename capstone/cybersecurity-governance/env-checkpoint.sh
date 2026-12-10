#!/usr/bin/env bash
# Environment Checkpoint - Team 5, Cybersecurity and Governance track.
#
# Runs the course Environment Checkpoint against the Team 5 k3d cluster,
# prints PASS/FAIL for each check, and saves the full output to
# capstone/cybersecurity-governance/evidence/env-checkpoint-<UTC timestamp>.txt.
#
# Read-only: it does not create, change, or delete anything in the cluster.
# Use it at the start of the demo and again after the rebuild.
#
# Usage (from the repository root):
#   bash capstone/cybersecurity-governance/env-checkpoint.sh
#
# Optional overrides:
#   TEAM_CLUSTER=team-5   k3d cluster name (kubectl context must be k3d-<name>)
#   APP_PORT=8095         k3d load balancer port for the app
#
# Exit code: 0 if every check passed, 1 if any check failed,
# 2 if kubectl points at a cluster other than Team 5's.

set -u

TEAM_CLUSTER="${TEAM_CLUSTER:-team-5}"
APP_PORT="${APP_PORT:-8095}"
EXPECTED_CONTEXT="k3d-${TEAM_CLUSTER}"

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
OUT_DIR="${REPO_ROOT}/capstone/cybersecurity-governance/evidence"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
OUT="${OUT_DIR}/env-checkpoint-${STAMP}.txt"
mkdir -p "$OUT_DIR"

PASS=0
FAIL=0

log() { printf '%s\n' "$*" >>"$OUT"; }

# check "<description>" <function>
# Runs the function, saves its output to the evidence file, and prints
# PASS or FAIL depending on the function's exit code.
check() {
  local name="$1" fn="$2" output rc
  output="$("$fn" 2>&1)"
  rc=$?
  log ""
  log "### ${name}"
  log "$output"
  if (( rc == 0 )); then
    PASS=$((PASS + 1))
    printf 'PASS  %s\n' "$name" | tee -a "$OUT"
  else
    FAIL=$((FAIL + 1))
    printf 'FAIL  %s\n' "$name" | tee -a "$OUT"
  fi
}

# ---- individual checks -----------------------------------------------------

check_context() {
  local ctx
  ctx="$(kubectl config current-context 2>&1)" || { echo "$ctx"; return 1; }
  echo "current-context: $ctx (expected $EXPECTED_CONTEXT)"
  [[ "$ctx" == "$EXPECTED_CONTEXT" ]]
}

check_cluster() {
  k3d cluster list "$TEAM_CLUSTER"
}

check_nodes() {
  local nodes
  nodes="$(kubectl get nodes --no-headers 2>&1)" || { echo "$nodes"; return 1; }
  echo "$nodes"
  [[ -n "$nodes" ]] || return 1
  # Every node's STATUS column must be exactly "Ready".
  ! awk '$2 != "Ready"' <<<"$nodes" | grep -q .
}

check_deployments() {
  local d rc=0
  for d in db flask nginx; do
    kubectl rollout status "deployment/$d" -n default --timeout=60s || rc=1
  done
  kubectl get pods -n default -o wide
  return "$rc"
}

check_monitoring() {
  local pods
  pods="$(kubectl get pods -n monitoring --no-headers 2>&1)" || { echo "$pods"; return 1; }
  echo "$pods"
  [[ -n "$pods" ]] || return 1
  # Every monitoring pod must be Running.
  ! awk '$3 != "Running"' <<<"$pods" | grep -q .
}

check_netpol() {
  kubectl get networkpolicy -n default &&
    kubectl get networkpolicy default-deny-ingress -n default >/dev/null
}

check_serviceaccount() {
  kubectl get serviceaccount flask-app -n default
}

check_health() {
  local code
  code="$(curl -sS -o /dev/null -w '%{http_code}' "http://localhost:${APP_PORT}/health" 2>&1)"
  echo "GET http://localhost:${APP_PORT}/health -> HTTP ${code}"
  [[ "$code" == "200" ]]
}

# ---- run -------------------------------------------------------------------

{
  echo "Environment Checkpoint - Team 5 (${TEAM_CLUSTER})"
  echo "Host: $(hostname)  User: $(id -un)"
  echo "Started (UTC): $(date -u --iso-8601=seconds 2>/dev/null || date -u)"
  echo "Repo commit: $(git -C "$REPO_ROOT" rev-parse --short HEAD 2>/dev/null || echo unknown)"
} >"$OUT"

echo "Environment Checkpoint - Team 5 (${TEAM_CLUSTER})"

# Stop early if kubectl is pointed at another team's cluster: the shared VM
# hosts several clusters and every later check would describe the wrong one.
check "kubectl context is ${EXPECTED_CONTEXT}" check_context
if (( FAIL > 0 )); then
  msg="Stopping: kubectl is not using ${EXPECTED_CONTEXT}. Fix the context (see RUNBOOK section 2.2) and rerun."
  echo "$msg" | tee -a "$OUT"
  echo "Saved: $OUT"
  exit 2
fi

check "k3d cluster ${TEAM_CLUSTER} exists"                check_cluster
check "All nodes Ready"                                    check_nodes
check "db, flask, nginx Deployments rolled out"            check_deployments
check "Prometheus pods Running (namespace monitoring)"     check_monitoring
check "NetworkPolicies present, incl. default-deny-ingress" check_netpol
check "ServiceAccount flask-app exists"                    check_serviceaccount
check "App /health returns 200 on port ${APP_PORT}"        check_health

summary="Result: ${PASS} passed, ${FAIL} failed"
echo "$summary" | tee -a "$OUT"
echo "Saved: $OUT"

(( FAIL == 0 ))
