#!/usr/bin/env bash
# Сначала ставит шаблоны и ограничения Gatekeeper, затем dry-run=server.
# Admission вызывается, поды в кластере не остаются.
# Небезопасные манифесты должен отклонить PodSecurity или Gatekeeper.
# Безопасные должны пройти оба.
set -uo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
fail=0

if ! kubectl get crd constrainttemplates.templates.gatekeeper.sh >/dev/null 2>&1; then
  echo "FAIL Gatekeeper CRD is not installed"
  exit 1
fi

kubectl apply -f "$root/01-create-namespace.yaml"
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
if [[ "$ready" -ne 1 ]]; then
  echo "FAIL constraint templates are not ready"
  exit 1
fi
kubectl apply -f "$root/gatekeeper/constraints/"

# Тот же зазор, что в validate-security.sh: dry-run до enforced: true
# ещё не видит новое ограничение.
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

for file in "$root"/insecure-manifests/*.yaml; do
  if kubectl apply --dry-run=server -f "$file" >/tmp/psa-check.out 2>&1; then
    echo "FAIL accepted: $file"
    fail=1
  else
    echo "OK rejected: $(basename "$file")"
  fi
done

for file in "$root"/secure-manifests/*.yaml; do
  if kubectl apply --dry-run=server -f "$file" >/tmp/psa-check.out 2>&1; then
    echo "OK accepted: $(basename "$file")"
  else
    echo "FAIL rejected: $file"
    cat /tmp/psa-check.out
    fail=1
  fi
done

exit "$fail"
