# Роли доступа к кластеру Kubernetes

Роли собраны по первым трём заданиям. Персональные данные клиентов и собственников, финансовый учёт и команды замка квартиры нельзя отдавать всем, кто просто деплоит сервис. Четыре домена компании (продажи, ЖКУ, финансы, дата) живут в своих неймспейсах: разработчик, DevOps и хранитель секретов привязаны только к своему.

Настройка инфраструктуры и доступ к секретам разделены. DevOps домена меняет NetworkPolicy, Ingress, квоты и LimitRange и секреты не читает. Секрет партнёра из задания 3 кладёт хранитель секретов домена ЖКУ. Разработчик до секретов не допускается. Специалист по ИБ секреты и RBAC только читает. `cluster-admin` не выдаётся никому.

Неймспейсы создаёт `create-roles.sh` от администратора, который запускает скрипты. Дневные роли право удалять неймспейсы не получают.

Роль `domain-developer` не включает `get` на secrets. Это не закрывает обход через под, который монтирует секрет по имени: такой запрет делается admission-политикой, она в это задание не входит.

У доменных пользователей контекст kubectl сразу смотрит в свой неймспейс. Без `--namespace` команда `kubectl get pods` пошла бы в `default`, где у них нет RoleBinding, и получила бы отказ.

Права в таблице совпадают с ClusterRole в `create-roles.sh`.

| Роль | Права роли | Группы пользователей |
| --- | --- | --- |
| view-only | get, list, watch: pods, pods/log, services, configmaps, namespaces, nodes, events, persistentvolumeclaims, serviceaccounts, deployments, replicasets, statefulsets, daemonsets, jobs, cronjobs, networkpolicies, ingresses. Без secrets и без изменяющих глаголов. | viewers — операционные менеджеры и аналитики. |
| domain-developer | В неймспейсе домена, глаголы get, list, watch, create, update, patch, delete: pods, pods/log, services, configmaps, events, persistentvolumeclaims, deployments, replicasets, statefulsets, daemonsets, jobs, cronjobs. Без secrets, без Role, RoleBinding и NetworkPolicy. | sales-devs, housing-devs, finance-devs, data-devs. Каждый в своём неймспейсе: sales, housing, finance, data. |
| namespace-operator | В неймспейсе домена: get, list, watch, create, update, patch, delete на resourcequotas, limitranges, networkpolicies, ingresses. get, list, watch на pods, pods/log, services, configmaps, events, deployments, replicasets, statefulsets, daemonsets, jobs, cronjobs. Без secrets, без удаления неймспейсов и без записи в roles, rolebindings, clusterroles, clusterrolebindings. | sales-devops, housing-devops, finance-devops, data-devops. DevOps настраивает инфраструктуру своего домена и секреты не видит. |
| secret-operator | В неймспейсе домена: get, list, watch, create, update, patch, delete на secrets. Других ресурсов роль не даёт. | sales-secrets, housing-secrets, finance-secrets, data-secrets. Секрет партнёра в housing кладёт хранитель housing-secrets. |
| secret-auditor | get, list, watch: secrets, roles, rolebindings, clusterroles, clusterrolebindings, pods, serviceaccounts, events, namespaces. Без create, update, delete. | security — специалист по ИБ. |

Пользователи, которых создаёт `create-users.sh`:

| Пользователь | Группа в сертификате | Куда привязан |
| --- | --- | --- |
| petr-manager | viewers | ClusterRole view-only, неймспейс в контексте не задан |
| ivan-sales | sales-devs | RoleBinding в неймспейсе sales, контекст `--namespace=sales` |
| maria-housing | housing-devs | RoleBinding в неймспейсе housing, контекст `--namespace=housing` |
| sergey-finance | finance-devs | RoleBinding в неймспейсе finance, контекст `--namespace=finance` |
| daria-data | data-devs | RoleBinding в неймспейсе data, контекст `--namespace=data` |
| olga-sales | sales-devops | RoleBinding namespace-operator в sales, контекст `--namespace=sales` |
| olga-housing | housing-devops | RoleBinding namespace-operator в housing, контекст `--namespace=housing` |
| olga-finance | finance-devops | RoleBinding namespace-operator в finance, контекст `--namespace=finance` |
| olga-data | data-devops | RoleBinding namespace-operator в data, контекст `--namespace=data` |
| nina-sales | sales-secrets | RoleBinding secret-operator в sales, контекст `--namespace=sales` |
| nina-housing | housing-secrets | RoleBinding secret-operator в housing, контекст `--namespace=housing` |
| nina-finance | finance-secrets | RoleBinding secret-operator в finance, контекст `--namespace=finance` |
| nina-data | data-secrets | RoleBinding secret-operator в data, контекст `--namespace=data` |
| anna-security | security | ClusterRole secret-auditor, неймспейс в контексте не задан |

Порядок на пустом Minikube: `create-users.sh`, затем `create-roles.sh`, затем `bind-users.sh`.
