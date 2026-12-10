#!/usr/bin/env bash
set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"
EVIDENCE_ROOT="$SCRIPT_DIR/evidence"
RUN_ID="$(date -u +%Y%m%dT%H%M%SZ)"
OUT="$EVIDENCE_ROOT/$RUN_ID"
START_SECONDS=$SECONDS
TIME_BUDGET=240
FAILURES=0
TEST_NAMESPACE="cyber-evidence-$$"
TEMP_PODS=()
CLEANED=false

if [[ -e "$OUT" ]]; then
  echo "Evidence directory already exists: $OUT" >&2
  exit 2
fi
mkdir -p "$OUT"

cleanup() {
  local pod_ref namespace pod cleanup_failures=0 remaining pod_state
  [[ "$CLEANED" == true ]] && return
  for pod_ref in "${TEMP_PODS[@]}"; do
    IFS='/' read -r namespace pod <<<"$pod_ref"
    if ! kubectl delete pod "$pod" -n "$namespace" --ignore-not-found \
      --wait=false >>"$OUT/cleanup.txt" 2>&1; then
      cleanup_failures=$((cleanup_failures + 1))
      continue
    fi
    remaining=25
    while (( remaining > 0 )); do
      pod_state="$(kubectl get pod "$pod" -n "$namespace" --ignore-not-found \
        -o name 2>>"$OUT/cleanup.txt")"
      if (( $? != 0 )); then
        cleanup_failures=$((cleanup_failures + 1))
        break
      fi
      if [[ -z "$pod_state" ]]; then
        break
      fi
      printf '%s\n' "$pod_state" >>"$OUT/cleanup.txt"
      sleep 1
      remaining=$((remaining - 1))
    done
    if (( remaining == 0 )); then
      printf 'Timed out waiting for pod %s/%s deletion.\n' "$namespace" "$pod" \
        >>"$OUT/cleanup.txt"
      cleanup_failures=$((cleanup_failures + 1))
    fi
  done
  if ! kubectl delete namespace "$TEST_NAMESPACE" --ignore-not-found \
    --wait=false >>"$OUT/cleanup.txt" 2>&1; then
    cleanup_failures=$((cleanup_failures + 1))
  fi
  if (( cleanup_failures > 0 )); then
    printf 'Temporary-resource cleanup failed; inspect cleanup.txt.\n' \
      >>"$OUT/summary.txt"
    FAILURES=$((FAILURES + cleanup_failures))
  fi
  CLEANED=true
}
trap cleanup EXIT

remaining_seconds() {
  local remaining=$((TIME_BUDGET - (SECONDS - START_SECONDS)))
  if (( remaining < 1 )); then
    echo 1
  else
    echo "$remaining"
  fi
}

run_capture() {
  local label="$1"
  local output="$2"
  shift 2
  local rc

  {
    printf '$'
    printf ' %q' "$@"
    printf '\n'
  } >"$output"

  if ! command -v "$1" >/dev/null 2>&1; then
    printf 'NOT RUN: required command not found: %s\n' "$1" >>"$output"
    rc=127
  elif command -v timeout >/dev/null 2>&1; then
    timeout --signal=TERM --kill-after=5 "$(remaining_seconds)" "$@" \
      >>"$output" 2>&1
    rc=$?
  else
    "$@" >>"$output" 2>&1
    rc=$?
  fi

  printf '\nExit code: %s\n' "$rc" >>"$output"
  if (( rc != 0 )); then
    printf '%s: command failed (exit %s); see %s\n' "$label" "$rc" "$output" \
      >>"$OUT/summary.txt"
    FAILURES=$((FAILURES + 1))
  else
    printf '%s: completed; see %s\n' "$label" "$output" >>"$OUT/summary.txt"
  fi
  return 0
}

run_scanner() {
  local label="$1"
  local report="$2"
  local command_name="$3"
  shift 3
  local rc
  local log="${report%.json}.log"

  {
    printf '$'
    printf ' %q' "$@"
    printf '\n'
  } >"$log"

  if ! command -v "$command_name" >/dev/null 2>&1; then
    printf 'NOT RUN: required scanner not found: %s\n' "$command_name" \
      >"${report%.json}.NOT-RUN.txt"
    printf 'Exit code: 127\n' >>"$log"
    FAILURES=$((FAILURES + 1))
    printf '%s: scanner not found; see %s\n' "$label" "${report%.json}.NOT-RUN.txt" \
      >>"$OUT/summary.txt"
    return 0
  fi

  if (( SECONDS - START_SECONDS >= TIME_BUDGET )); then
    printf 'NOT RUN: collector time budget exhausted before %s\n' "$label" \
      >"${report%.json}.NOT-RUN.txt"
    printf 'Exit code: 124\n' >>"$log"
    FAILURES=$((FAILURES + 1))
    printf '%s: time budget exhausted\n' "$label" >>"$OUT/summary.txt"
    return 0
  fi

  timeout --signal=TERM --kill-after=5 "$(remaining_seconds)" "$@" \
    >>"$log" 2>&1
  rc=$?
  printf '\nExit code: %s\n' "$rc" >>"$log"
  if (( rc != 0 )); then
    FAILURES=$((FAILURES + 1))
    printf '%s: command failed (exit %s); see %s\n' "$label" "$rc" "$log" \
      >>"$OUT/summary.txt"
  else
    printf '%s: completed; see %s\n' "$label" "$report" >>"$OUT/summary.txt"
  fi
}

printf 'Evidence run: %s\n' "$RUN_ID" >"$OUT/summary.txt"
printf 'Repository: %s\n' "$REPO_ROOT" >"$OUT/metadata.txt"
git -C "$REPO_ROOT" rev-parse HEAD >>"$OUT/metadata.txt" 2>&1 || true
git -C "$REPO_ROOT" status --short >>"$OUT/metadata.txt" 2>&1 || true
kubectl config current-context >>"$OUT/metadata.txt" 2>&1 || true
date -u --iso-8601=seconds >>"$OUT/metadata.txt" 2>&1 || date -u >>"$OUT/metadata.txt"

run_capture "Cluster nodes" "$OUT/cluster-nodes.txt" \
  kubectl get nodes -o wide
run_capture "Application deployments" "$OUT/application-deployments.txt" \
  kubectl get deployments flask db nginx -o wide
run_capture "NetworkPolicies" "$OUT/network-policies.txt" \
  kubectl get networkpolicy -n default -o wide
run_capture "Flask security context" "$OUT/flask-security-context.txt" \
  kubectl get deployment flask -n default \
  -o 'jsonpath={.spec.template.spec.containers[0].securityContext}{"\n"}'
run_capture "Flask ServiceAccount assignment" "$OUT/flask-serviceaccount-assignment.txt" \
  kubectl get deployment flask -n default \
  -o 'jsonpath={.spec.template.spec.serviceAccountName}{"\n"}'
run_capture "Flask ServiceAccount configuration" "$OUT/flask-serviceaccount-config.txt" \
  kubectl get serviceaccount flask-app -n default \
  -o 'jsonpath={.automountServiceAccountToken}{"\n"}'

IMAGE_LIVE="$(kubectl get deployment flask -n default \
  -o 'jsonpath={.spec.template.spec.containers[0].image}' 2>/dev/null || true)"
if [[ -z "$IMAGE_LIVE" ]]; then
  IMAGE_LIVE="week-2-flask:latest"
fi
IMAGE_AFTER="${CYBER_IMAGE_AFTER:-$IMAGE_LIVE}"
printf 'Live Flask image: %s\n' "$IMAGE_AFTER" >"$OUT/image-targets.txt"
if [[ "$IMAGE_AFTER" != "$IMAGE_LIVE" ]]; then
  printf 'Note: after image is an explicitly supplied candidate; it is not asserted to be deployed.\n' \
    >>"$OUT/image-targets.txt"
fi

if [[ -n "${CYBER_IMAGE_BEFORE:-}" ]]; then
  printf 'Before image: %s\n' "$CYBER_IMAGE_BEFORE" >>"$OUT/image-targets.txt"
  run_scanner "Before-image vulnerability scan" \
    "$OUT/trivy-image-before.json" trivy \
    trivy image --scanners vuln --format json --output "$OUT/trivy-image-before.json" \
    --timeout 90s --exit-code 0 "$CYBER_IMAGE_BEFORE"
else
  printf 'NOT RUN: set CYBER_IMAGE_BEFORE to the recorded pre-remediation image tag.\n' \
    >"$OUT/trivy-image-before.NOT-RUN.txt"
  printf 'No before-image supplied; no before/after comparison can be claimed.\n' \
    >>"$OUT/image-targets.txt"
  FAILURES=$((FAILURES + 1))
fi

run_scanner "After-image vulnerability scan" "$OUT/trivy-image-after.json" trivy \
  trivy image --scanners vuln --format json --output "$OUT/trivy-image-after.json" \
  --timeout 90s --exit-code 0 "$IMAGE_AFTER"
run_scanner "Manifest configuration scan" "$OUT/trivy-manifests.json" trivy \
  trivy config --format json --output "$OUT/trivy-manifests.json" \
  --timeout 90s "$REPO_ROOT/manifests"

if command -v gitleaks >/dev/null 2>&1; then
  (
    cd "$REPO_ROOT" &&
      gitleaks git --redact --report-format json \
        --report-path "$OUT/gitleaks-report.json"
  ) >"$OUT/gitleaks.log" 2>&1
  GITLEAKS_RC=$?
  printf 'Exit code: %s\n' "$GITLEAKS_RC" >>"$OUT/gitleaks.log"
  if (( GITLEAKS_RC != 0 )); then
    FAILURES=$((FAILURES + 1))
    printf 'Full-history gitleaks: findings or command error (exit %s); inspect the redacted report and log\n' \
      "$GITLEAKS_RC" >>"$OUT/summary.txt"
  else
    printf 'Full-history gitleaks: completed; redacted report at %s\n' \
      "$OUT/gitleaks-report.json" >>"$OUT/summary.txt"
  fi
else
  printf 'NOT RUN: gitleaks is not installed; no secrets scan result is claimed.\n' \
    >"$OUT/gitleaks-report.NOT-RUN.txt"
  FAILURES=$((FAILURES + 1))
  printf 'Full-history gitleaks: scanner not found\n' >>"$OUT/summary.txt"
fi

CHECKOV_BIN="${CHECKOV_BIN:-$HOME/cybersecurity-governance-venv/bin/checkov}"
if [[ -x "$CHECKOV_BIN" ]]; then
  CHECKOV_RAW="$OUT/.checkov-raw.json"
  CHECKOV_SUMMARY="$OUT/checkov-manifests-summary.json"
  timeout --signal=TERM --kill-after=5 "$(remaining_seconds)" "$CHECKOV_BIN" \
    -d "$REPO_ROOT/manifests" --framework kubernetes --output json \
    >"$CHECKOV_RAW" 2>"$OUT/checkov.log"
  CHECKOV_RC=$?
  if python3 - "$CHECKOV_RAW" "$CHECKOV_SUMMARY" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as source:
    report = json.load(source)
results = report.get("results", {})
summary = report.get("summary", {})
safe = {
    "scanner": "Checkov",
    "version": summary.get("checkov_version", "unknown"),
    "passed_checks": len(results.get("passed_checks", [])),
    "failed_checks": len(results.get("failed_checks", [])),
    "skipped_checks": len(results.get("skipped_checks", [])),
    "failed_check_ids": sorted({
        finding.get("check_id", "unknown")
        for finding in results.get("failed_checks", [])
    }),
}
with open(sys.argv[2], "w", encoding="utf-8") as output:
    json.dump(safe, output, indent=2)
    output.write("\n")
PY
  then
    rm -f "$CHECKOV_RAW"
    if (( CHECKOV_RC != 0 )); then
      FAILURES=$((FAILURES + 1))
      printf 'Kubernetes manifest policy scan: completed with findings (exit %s); sanitized summary at %s\n' \
        "$CHECKOV_RC" "$CHECKOV_SUMMARY" >>"$OUT/summary.txt"
    else
      printf 'Kubernetes manifest policy scan: completed; sanitized summary at %s\n' \
        "$CHECKOV_SUMMARY" >>"$OUT/summary.txt"
    fi
  else
    rm -f "$CHECKOV_RAW"
    FAILURES=$((FAILURES + 1))
    printf 'Kubernetes manifest policy scan: unable to parse scanner report; see checkov.log\n' \
      >>"$OUT/summary.txt"
  fi
else
  printf 'NOT RUN: Checkov not found at %s; install it in the course virtualenv.\n' \
    "$CHECKOV_BIN" >"$OUT/checkov-manifests.NOT-RUN.txt"
  FAILURES=$((FAILURES + 1))
fi

if command -v kube-score >/dev/null 2>&1; then
  {
    printf '$ kubectl get deployment flask db nginx -o yaml | kube-score score -\n'
    kubectl get deployment flask db nginx -n default -o yaml 2>&1 |
      kube-score score - 2>&1
    PIPE_RC=("${PIPESTATUS[@]}")
    printf '\nExit codes: kubectl=%s kube-score=%s\n' \
      "${PIPE_RC[0]}" "${PIPE_RC[1]}"
    if (( PIPE_RC[0] != 0 || PIPE_RC[1] != 0 )); then
      FAILURES=$((FAILURES + 1))
    fi
  } >"$OUT/kube-score-live-workloads.txt"
else
  printf 'NOT RUN: kube-score is not installed.\n' \
    >"$OUT/kube-score-live-workloads.NOT-RUN.txt"
  FAILURES=$((FAILURES + 1))
fi

{
  printf 'identity\tverb\tresource\texpected\tactual\tresult\n'
  RBAC_CASES=(
    'system:serviceaccount:default:flask-app|get|configmaps|yes'
    'system:serviceaccount:default:flask-app|list|configmaps|yes'
    'system:serviceaccount:default:flask-app|get|secrets|no'
    'system:serviceaccount:default:flask-app|get|pods|no'
    'system:serviceaccount:default:flask-app|create|configmaps|no'
    'system:serviceaccount:default:default|get|configmaps|no'
    'system:serviceaccount:default:default|get|secrets|no'
    'system:serviceaccount:default:default|get|pods|no'
  )
  for case in "${RBAC_CASES[@]}"; do
    IFS='|' read -r identity verb resource expected <<<"$case"
    actual="$(kubectl auth can-i "$verb" "$resource" --as="$identity" \
      -n default 2>&1)"
    rc=$?
    if (( rc <= 1 )) && [[ "$actual" == "$expected" ]]; then
      result="PASS"
    else
      result="FAIL"
      FAILURES=$((FAILURES + 1))
    fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$identity" "$verb" "$resource" \
      "$expected" "$actual" "$result"
  done
} >"$OUT/rbac-checks.txt"

probe_network_policy() {
  local namespace="$1"
  local pod="$2"
  local target="db.default.svc.cluster.local"
  local report="$3"
  local test_node

  {
    printf 'Test: pod in namespace %s must not connect to %s:5432\n' \
      "$namespace" "$target"
    printf 'Expected: Flask positive control succeeds; DNS resolves; TCP connection is blocked.\n'
  } >"$report"

  test_node="$(kubectl get pods -n default -l app=flask \
    -o 'jsonpath={.items[0].spec.nodeName}' 2>/dev/null || true)"
  if [[ -z "$test_node" ]]; then
    printf 'RESULT: ERROR - no running Flask pod available as an image/node reference.\n' \
      >>"$report"
    FAILURES=$((FAILURES + 1))
    return
  fi

  if ! kubectl exec deployment/flask -n default -- python3 -c \
    'import socket; socket.create_connection(("db.default.svc.cluster.local",5432),timeout=3).close()' \
    >>"$report" 2>&1; then
    printf 'RESULT: ERROR - allowed Flask-to-database positive control failed.\n' \
      >>"$report"
    FAILURES=$((FAILURES + 1))
    return
  fi
  printf 'Positive control: Flask successfully connected to the database.\n' \
    >>"$report"

  local overrides
  overrides="$(printf '{"apiVersion":"v1","spec":{"nodeName":"%s","containers":[{"name":"%s","image":"week-2-flask:latest","imagePullPolicy":"IfNotPresent","command":["python3","-c"],"args":["import time; time.sleep(180)"],"resources":{"requests":{"cpu":"10m","memory":"16Mi"},"limits":{"cpu":"100m","memory":"32Mi"}},"securityContext":{"runAsNonRoot":true,"runAsUser":1000,"allowPrivilegeEscalation":false,"readOnlyRootFilesystem":true,"capabilities":{"drop":["ALL"]}}}]}}' "$test_node" "$pod")"
  if ! kubectl run "$pod" -n "$namespace" --image=week-2-flask:latest \
    --image-pull-policy=IfNotPresent \
    --restart=Never --overrides="$overrides" \
    >>"$report" 2>&1; then
    printf 'RESULT: ERROR - unable to create the temporary test pod.\n' >>"$report"
    FAILURES=$((FAILURES + 1))
    return
  fi
  TEMP_PODS+=("$namespace/$pod")

  if ! kubectl wait --for=condition=Ready "pod/$pod" -n "$namespace" \
    --timeout=50s >>"$report" 2>&1; then
    printf 'RESULT: ERROR - test pod did not become ready; not counted as blocked.\n' \
      >>"$report"
    FAILURES=$((FAILURES + 1))
    return
  fi

  if ! kubectl exec "$pod" -n "$namespace" -- python3 -c \
    "import socket; socket.gethostbyname('$target'); print('DNS resolved')" \
    >>"$report" 2>&1; then
    printf 'RESULT: ERROR - DNS failed; not counted as a NetworkPolicy block.\n' \
      >>"$report"
    FAILURES=$((FAILURES + 1))
    return
  fi

  local probe
  probe='import socket, sys
target = "db.default.svc.cluster.local"
try:
    socket.create_connection((target, 5432), timeout=3).close()
except OSError as exc:
    print(f"TCP blocked: {type(exc).__name__}")
else:
    print("TCP unexpectedly connected")
    sys.exit(1)'
  if kubectl exec "$pod" -n "$namespace" -- python3 -c "$probe" \
    >>"$report" 2>&1; then
    if grep -q 'TCP blocked:' "$report"; then
      printf 'RESULT: PASS - TCP connection was blocked after DNS and positive-control checks.\n' \
        >>"$report"
    else
      printf 'RESULT: FAIL - TCP connection unexpectedly succeeded.\n' >>"$report"
      FAILURES=$((FAILURES + 1))
    fi
  else
    printf 'RESULT: ERROR - TCP probe failed to execute; result not counted as blocked.\n' \
      >>"$report"
    FAILURES=$((FAILURES + 1))
  fi
}

{
  printf 'NetworkPolicy negative tests; only temporary pods created by this script are used.\n'
  printf 'The temporary test namespace is %s.\n' "$TEST_NAMESPACE"
} >"$OUT/netpol-tests.txt"
probe_network_policy default "cyber-evidence-default-$$" \
  "$OUT/netpol-default-namespace.txt"
if kubectl create namespace "$TEST_NAMESPACE" >>"$OUT/netpol-tests.txt" 2>&1; then
  probe_network_policy "$TEST_NAMESPACE" "cyber-evidence-other-$$" \
    "$OUT/netpol-other-namespace.txt"
else
  printf 'RESULT: ERROR - unable to create a temporary namespace; second test not run.\n' \
    >"$OUT/netpol-other-namespace.txt"
  FAILURES=$((FAILURES + 1))
fi
cat "$OUT/netpol-default-namespace.txt" "$OUT/netpol-other-namespace.txt" \
  >>"$OUT/netpol-tests.txt"

cleanup
trap - EXIT

ELAPSED=$((SECONDS - START_SECONDS))
{
  printf '\nElapsed seconds: %s\n' "$ELAPSED"
  printf 'Failure/not-run count: %s\n' "$FAILURES"
  if (( ELAPSED < 300 )); then
    printf 'Five-minute target: met for this collector run.\n'
  else
    printf 'Five-minute target: NOT met for this collector run.\n'
  fi
  printf 'Evidence directory: %s\n' "$OUT"
} >>"$OUT/summary.txt"
cat "$OUT/summary.txt"

if (( FAILURES > 0 || ELAPSED >= 300 )); then
  exit 1
fi
