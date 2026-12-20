#!/usr/bin/env bash
# PodSecurity restricted на namespace и отказ Gatekeeper на поде,
# который restricted проходит, но оставляет корневую файловую систему доступной на запись.
set -uo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
fail=0

if ! kubectl get --raw=/readyz >/tmp/cluster.out 2>&1; then
  echo "FAIL cluster is unavailable"
  cat /tmp/cluster.out
  exit 1
fi

enforce=$(kubectl get ns audit-zone -o jsonpath='{.metadata.labels.pod-security\.kubernetes\.io/enforce}' 2>/dev/null || true)
if [[ "$enforce" == "restricted" ]]; then
  echo "OK PodSecurity enforce=restricted"
else
  echo "FAIL namespace audit-zone enforce=${enforce:-missing}"
  fail=1
fi

if ! kubectl get crd constrainttemplates.templates.gatekeeper.sh >/dev/null 2>&1; then
  echo "FAIL Gatekeeper CRD is not installed"
  exit 1
fi

kubectl apply -f "$root/gatekeeper/constraint-templates/"
for _ in $(seq 1 20); do
  ready=1
  for name in k8sdisallowprivileged k8sdisallowhostpath k8srequirerunasnonroot; do
    created=$(kubectl get constrainttemplate "$name" -o jsonpath='{.status.created}' 2>/dev/null || true)
    [[ "$created" == "true" ]] || ready=0
  done
  [[ "$ready" -eq 1 ]] && break
  sleep 2
done
if [[ "${ready:-0}" -ne 1 ]]; then
  echo "FAIL constraint templates are not ready"
  exit 1
fi
kubectl apply -f "$root/gatekeeper/constraints/"

# Webhook подхватывает constraint не в момент apply. Пока enforced не true,
# под с записываемым корнем проходит, и это ложный провал Gatekeeper.
for _ in $(seq 1 30); do
  controllers=$(kubectl get k8srequirerunasnonroot require-run-as-non-root \
    -o jsonpath='{range .status.byPod[*]}{.id}{" "}{.enforced}{"\n"}{end}' 2>/dev/null \
    | grep controller-manager || true)
  if [[ -n "$controllers" ]] && ! grep -qv ' true$' <<<"$controllers"; then
    echo "OK require-run-as-non-root enforced"
    break
  fi
  sleep 2
done
if [[ -z "${controllers:-}" ]] || grep -qv ' true$' <<<"$controllers"; then
  echo "FAIL require-run-as-non-root is not enforced"
  exit 1
fi

for kind_name in \
  "k8sdisallowprivileged/disallow-privileged" \
  "k8sdisallowhostpath/disallow-hostpath" \
  "k8srequirerunasnonroot/require-run-as-non-root"; do
  if kubectl get "${kind_name%%/*}" "${kind_name##*/}" >/dev/null 2>&1; then
    echo "OK constraint ${kind_name##*/}"
  else
    echo "FAIL constraint ${kind_name##*/}"
    fail=1
  fi
done

if kubectl apply --dry-run=server -f - >/tmp/gk-check.out 2>&1 <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: pod-writable-root
  namespace: audit-zone
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 101
    runAsGroup: 101
    seccompProfile:
      type: RuntimeDefault
  containers:
    - name: nginx
      image: nginx:1.27
      securityContext:
        allowPrivilegeEscalation: false
        readOnlyRootFilesystem: false
        runAsNonRoot: true
        runAsUser: 101
        capabilities:
          drop:
            - ALL
EOF
then
  echo "FAIL Gatekeeper accepted a pod with a writable root filesystem"
  fail=1
elif grep -Eqi 'Unable to connect to the server|connection refused|i/o timeout|no such host|TLS handshake timeout|dial tcp' /tmp/gk-check.out; then
  echo "FAIL cluster unavailable, this is not a Gatekeeper rejection"
  cat /tmp/gk-check.out
  fail=1
elif grep -q 'validation.gatekeeper.sh' /tmp/gk-check.out; then
  echo "OK Gatekeeper rejected writable root filesystem"
else
  echo "FAIL rejection did not come from Gatekeeper"
  cat /tmp/gk-check.out
  fail=1
fi

exit "$fail"
