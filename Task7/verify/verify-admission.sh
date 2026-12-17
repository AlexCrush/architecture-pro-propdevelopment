#!/usr/bin/env bash
# PodSecurity restricted должен отклонить insecure-манифесты и принять secure.
# Проверка через server dry-run: admission вызывается, поды в кластере не остаются.
set -uo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
fail=0

kubectl apply -f "$root/01-create-namespace.yaml"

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
