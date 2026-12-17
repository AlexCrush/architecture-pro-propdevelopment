# Роли доступа к кластеру Kubernetes

Роли собраны по первым трём заданиям. Персональные данные клиентов и собственников, финансовый учёт и команды замка квартиры нельзя отдавать всем, кто просто деплоит сервис. Четыре домена компании (продажи, ЖКУ, финансы, дата) живут в своих неймспейсах: и разработчик, и DevOps домена привязаны только к своему. Иначе DevOps продаж удалит неймспейс финансов и перепишет там сетевые политики.

Секрет партнёра из задания 3 кому-то нужно положить в кластер. Это делает DevOps домена ЖКУ: роль `namespace-operator` в неймспейсе `housing` создаёт и меняет Secret. Разработчик до секретов не допускается. Специалист по ИБ секреты и RBAC только читает. `cluster-admin` не выдаётся никому.

Неймспейсы создаёт `create-roles.sh` от администратора, который запускает скрипты. Дневная роль DevOps право удалять неймспейсы не получает.

Роль `domain-developer` не включает `get` на secrets. Это не закрывает обход через под, который монтирует секрет по имени: такой запрет делается admission-политикой, она в это задание не входит.

У доменных пользователей контекст kubectl сразу смотрит в свой неймспейс. Без `--namespace` команда `kubectl get pods` пошла бы в `default`, где у них нет RoleBinding, и получила бы отказ.

| Роль | Права роли | Группы пользователей |
| --- | --- | --- |
| view-only | get, list, watch на поды, логи подов, сервисы, configmap, serviceaccounts, events, persistentvolumeclaims, deployments и прочие workload, неймспейсы, nodes, network policy и ingress. Без secrets и без любых изменяющих глаголов. | viewers — операционные менеджеры и аналитики. Им нужно видеть состояние продуктов, а не настраивать кластер. |
| domain-developer | В одном неймспейсе домена: create, update, patch, delete, get, list, watch на поды, deployments, services, configmaps, jobs, persistentvolumeclaims, чтение логов подов. Без secrets, без Role и RoleBinding, без NetworkPolicy. | sales-devs, housing-devs, finance-devs, data-devs — разработчики функциональных команд четырёх доменов. Каждый связан со своим неймспейсом: sales, housing, finance, data. |
| namespace-operator | В одном неймспейсе домена: create, update, patch, delete, get, list, watch на NetworkPolicy, Ingress, ResourceQuota, LimitRange и secrets. Чтение подов, сервисов, configmap, events и workload. Без удаления неймспейсов и без записи в roles, rolebindings, clusterroles, clusterrolebindings. | sales-devops, housing-devops, finance-devops, data-devops — DevOps функциональной команды своего домена. Секрет партнёра в housing кладёт housing-devops. |
| secret-auditor | get, list, watch на secrets и на все объекты RBAC во всём кластере. Без create, update, delete. | security — специалист по ИБ. Ему нужно видеть секреты и кто какие права получил, без права эти права и секреты менять. |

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
| anna-security | security | ClusterRole secret-auditor, неймспейс в контексте не задан |

Порядок на пустом Minikube: `create-users.sh`, затем `create-roles.sh`, затем `bind-users.sh`.
