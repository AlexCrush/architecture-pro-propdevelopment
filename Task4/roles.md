# Роли доступа к кластеру Kubernetes

Роли собраны по первым трём заданиям. Персональные данные клиентов и собственников, финансовый учёт и команды замка квартиры нельзя отдавать всем, кто просто деплоит сервис: чтение секретов есть только у ИБ. Четыре домена компании (продажи, ЖКУ, финансы, дата) деплоят приложения каждый в своём неймспейсе, поэтому разработчик продаж не попадает в неймспейс, где лежит адаптер умного дома. Операционные менеджеры смотрят кластер и ничего в нём не меняют. DevOps настраивает кластер, в том числе сетевые политики, но не выдаёт себе права на секреты и не создаёт привязок ролей. `cluster-admin` не выдаётся никому: в кейсе как раз лишние права у партнёра и у связки RoleBinding.

Роль `domain-developer` не включает `get` на secrets. Это не закрывает обход через под, который монтирует секрет по имени: такой запрет делается admission-политикой, она в это задание не входит.

| Роль | Права роли | Группы пользователей |
| --- | --- | --- |
| view-only | get, list, watch на поды, сервисы, configmap, workload, неймспейсы, network policy и ingress. Без secrets и без любых изменяющих глаголов. | viewers — операционные менеджеры и аналитики. Им нужно видеть состояние продуктов, а не настраивать кластер. |
| domain-developer | В одном неймспейсе домена: create, update, patch, delete, get, list, watch на поды, deployments, services, configmaps, jobs, чтение логов подов. Без secrets, без Role и RoleBinding, без NetworkPolicy. | sales-devs, housing-devs, finance-devs, data-devs — разработчики функциональных команд четырёх доменов. Каждый связан со своим неймспейсом: sales, housing, finance, data. |
| cluster-operator | create, update, patch, delete, get, list, watch на неймспейсы, квоты, LimitRange, NetworkPolicy и Ingress. Чтение workload. Без secrets и без записи в roles, rolebindings, clusterroles, clusterrolebindings. | devops — инженеры эксплуатации и DevOps. Они настраивают кластер, включая сетевые политики между сервисами. |
| secret-auditor | get, list, watch на secrets и на все объекты RBAC во всём кластере. Без create, update, delete. | security — специалист по ИБ. Ему нужно видеть секреты и кто какие права получил, без права эти права раздавать. |

Пользователи, которых создаёт `create-users.sh`:

| Пользователь | Группа в сертификате | Куда привязан |
| --- | --- | --- |
| petr-manager | viewers | ClusterRole view-only |
| ivan-sales | sales-devs | RoleBinding в неймспейсе sales |
| maria-housing | housing-devs | RoleBinding в неймспейсе housing |
| sergey-finance | finance-devs | RoleBinding в неймспейсе finance |
| daria-data | data-devs | RoleBinding в неймспейсе data |
| olga-devops | devops | ClusterRole cluster-operator |
| anna-security | security | ClusterRole secret-auditor |

Порядок на пустом Minikube: `create-users.sh`, затем `create-roles.sh`, затем `bind-users.sh`.
