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

# name:group:namespace. Пустой namespace — кластерная роль, контекст без --namespace.
users=(
  "petr-manager:viewers:"
  "ivan-sales:sales-devs:sales"
  "maria-housing:housing-devs:housing"
  "sergey-finance:finance-devs:finance"
  "daria-data:data-devs:data"
  "olga-sales:sales-devops:sales"
  "olga-housing:housing-devops:housing"
  "olga-finance:finance-devops:finance"
  "olga-data:data-devops:data"
  "nina-sales:sales-secrets:sales"
  "nina-housing:housing-secrets:housing"
  "nina-finance:finance-secrets:finance"
  "nina-data:data-secrets:data"
  "anna-security:security:"
)

for entry in "${users[@]}"; do
  IFS=: read -r name group namespace <<< "$entry"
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
  if [[ -n "$namespace" ]]; then
    kubectl config set-context "$name" --cluster="$cluster" --user="$name" --namespace="$namespace" >/dev/null
  else
    kubectl config set-context "$name" --cluster="$cluster" --user="$name" >/dev/null
  fi
  echo "$name ($group${namespace:+, ns=$namespace})"
done
