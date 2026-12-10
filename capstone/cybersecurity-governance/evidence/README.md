# Evidence Directory

Run `../collect-evidence.sh` from the repository root or this directory's
parent. Each invocation writes a new UTC-timestamped subdirectory. Reports are
not overwritten.

The collector runs Kubernetes workload, RBAC, and NetworkPolicy checks and
invokes the available image/configuration/secret scanners. It reports an absent
tool or missing baseline image as **not run**, never as a pass. Network tests
create only uniquely named, resource-limited temporary pods and a temporary
namespace, then remove them.

## Authoring-workspace limitation

During authoring, the Team 5 cluster, Trivy, and Checkov were available. The
collector generated actual before/after Trivy image reports and a Trivy
manifest report. Checkov output is reduced to counts and failed check IDs to
avoid preserving manifest snippets. Gitleaks resolves to a binary that this
user cannot execute, and kube-score is absent; neither result is claimed.

The after image is a local candidate built after an OS-package upgrade; it was
not deployed. The collector requires `CYBER_IMAGE_BEFORE` for a comparison.
Re-run it on the course VM with an executable gitleaks, kube-score, the
appropriate before tag, and the intended deployment/candidate after tag before
marking all scanning criteria complete.

Never commit unredacted secret-scan output. The collector requests redaction
from gitleaks; inspect generated reports before committing them.
