#!/usr/bin/env bash
# Пользователи кластера. Kubernetes не хранит объект User:
# клиентский сертификат задаёт CN как имя и O как группу.
# Сертификаты пишутся в ./certs и встраиваются в текущий kubeconfig.
# Каталог certs содержит ключи, в репозиторий его класть не нужно.
set -euo pipefail

outdir="${1:-./certs}"
mkdir -p "$outdir"

cluster="$(kubectl config view --minify -o jsonpath='{.clusters[0].name}')"
if [[ -z "$cluster" ]]; then
  echo "нет текущего контекста kubectl, поднимите Minikube и переключитесь на него" >&2
  exit 1
fi

users=(
  "petr-manager:viewers"
  "ivan-sales:sales-devs"
  "maria-housing:housing-devs"
  "sergey-finance:finance-devs"
  "daria-data:data-devs"
  "olga-devops:devops"
  "anna-security:security"
)

for entry in "${users[@]}"; do
  name="${entry%%:*}"
  group="${entry##*:}"
  key="$outdir/$name.key"
  csr_file="$outdir/$name.csr"
  crt="$outdir/$name.crt"

  openssl req -new -newkey rsa:2048 -nodes \
    -keyout "$key" \
    -out "$csr_file" \
    -subj "/CN=${name}/O=${group}" >/dev/null 2>&1

  request="$(base64 -w0 "$csr_file")"
  kubectl delete csr "$name" --ignore-not-found >/dev/null
  cat <<EOF | kubectl apply -f -
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: ${name}
spec:
  request: ${request}
  signerName: kubernetes.io/kube-apiserver-client
  usages:
    - client auth
EOF
  kubectl certificate approve "$name" >/dev/null

  signed=""
  for _ in $(seq 1 30); do
    signed="$(kubectl get csr "$name" -o jsonpath='{.status.certificate}' 2>/dev/null || true)"
    if [[ -n "$signed" ]]; then
      break
    fi
    sleep 0.5
  done
  if [[ -z "$signed" ]]; then
    echo "кластер не подписал CSR для ${name}" >&2
    exit 1
  fi
  printf '%s' "$signed" | base64 -d > "$crt"

  kubectl config set-credentials "$name" \
    --client-certificate="$crt" \
    --client-key="$key" \
    --embed-certs=true >/dev/null
  kubectl config set-context "$name" --cluster="$cluster" --user="$name" >/dev/null
  echo "$name ($group)"
done
