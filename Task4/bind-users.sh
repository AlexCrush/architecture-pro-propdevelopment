#!/usr/bin/env bash
# Связывает пользователей из create-users.sh с ролями из create-roles.sh.
# Субъект User нужен для входа по сертификату, субъект Group — для следующего
# человека той же команды: у него в сертификате будет тот же O=.
set -euo pipefail

cat <<'EOF' | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: viewers
subjects:
  - kind: User
    name: petr-manager
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: viewers
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: view-only
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: sales-devs
  namespace: sales
subjects:
  - kind: User
    name: ivan-sales
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: sales-devs
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: domain-developer
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: housing-devs
  namespace: housing
subjects:
  - kind: User
    name: maria-housing
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: housing-devs
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: domain-developer
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: finance-devs
  namespace: finance
subjects:
  - kind: User
    name: sergey-finance
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: finance-devs
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: domain-developer
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: data-devs
  namespace: data
subjects:
  - kind: User
    name: daria-data
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: data-devs
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: domain-developer
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: sales-devops
  namespace: sales
subjects:
  - kind: User
    name: olga-sales
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: sales-devops
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: namespace-operator
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: housing-devops
  namespace: housing
subjects:
  - kind: User
    name: olga-housing
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: housing-devops
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: namespace-operator
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: finance-devops
  namespace: finance
subjects:
  - kind: User
    name: olga-finance
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: finance-devops
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: namespace-operator
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: data-devops
  namespace: data
subjects:
  - kind: User
    name: olga-data
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: data-devops
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: namespace-operator
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: sales-secrets
  namespace: sales
subjects:
  - kind: User
    name: nina-sales
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: sales-secrets
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: secret-operator
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: housing-secrets
  namespace: housing
subjects:
  - kind: User
    name: nina-housing
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: housing-secrets
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: secret-operator
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: finance-secrets
  namespace: finance
subjects:
  - kind: User
    name: nina-finance
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: finance-secrets
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: secret-operator
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: data-secrets
  namespace: data
subjects:
  - kind: User
    name: nina-data
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: data-secrets
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: secret-operator
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: security
subjects:
  - kind: User
    name: anna-security
    apiGroup: rbac.authorization.k8s.io
  - kind: Group
    name: security
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: secret-auditor
  apiGroup: rbac.authorization.k8s.io
EOF
