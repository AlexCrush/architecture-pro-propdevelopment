#!/usr/bin/env bash
# Проверяет метку PodSecurity и, если Gatekeeper уже стоит, что ограничения созданы.
set -uo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
fail=0

enforce=$(kubectl get ns audit-zone -o jsonpath='{.metadata.labels.pod-security\.kubernetes\.io/enforce}' 2>/dev/null || true)
if [[ "$enforce" == "restricted" ]]; then
  echo "OK PodSecurity enforce=restricted"
else
  echo "FAIL namespace audit-zone enforce=$enforce"
  fail=1
fi

if kubectl get crd constrainttemplates.templates.gatekeeper.sh >/dev/null 2>&1; then
  kubectl apply -f "$root/gatekeeper/constraint-templates/"
  kubectl apply -f "$root/gatekeeper/constraints/"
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
else
  echo "SKIP Gatekeeper CRD is not installed"
fi

exit "$fail"
