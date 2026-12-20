# Отчёт по результатам анализа Kubernetes Audit Log

Лог снят с kube-apiserver после `simulate-incident.sh`. Пользователь kubectl в этом кластере — `minikube-user`. В выжимке оставлены записи `ResponseComplete`.

## Подозрительные события

1. Доступ к секретам:
   - Кто: `minikube-user`, затем тот же запрос от имени `system:serviceaccount:secure-ops:monitoring`.
   - Где: `list` секретов в namespace `kube-system`, код 200 у администратора и 403 у сервисного аккаунта.
   - Почему подозрительно: скрипт искал `default-token`. В Kubernetes 1.37 таких секретов нет, поэтому до `get` конкретного секрета дело не дошло. Администратор всё равно прочитал список секретов `kube-system`. Учётка `monitoring` на этот список права не имела, API ответил 403. `kubectl auth can-i get secrets` для неё тоже вернул `no`.

2. Привилегированные поды:
   - Кто: `minikube-user`.
   - Комментарий: в namespace `secure-ops` создан `privileged-pod`, код 201. В контейнере `pwn` стоит `privileged: true`. Admission это пропустил: в аннотации аудита `pod-security.kubernetes.io/enforce-policy` равен `privileged:latest`.

3. Использование kubectl exec в чужом поде:
   - Кто: `minikube-user`.
   - Что делал: `exec` в `kube-system/coredns-559f6c778d-87km2`, команда `cat /etc/resolv.conf`. API ответил 101 и `decision=allow`. Это разрешение открыть поток, не успешная команда в поде. В выжимке у этих записей `commandCompleted: false`. Дальше kubelet соединение оборвал: `kube-apiserver-kubelet-client` не может делать `create` на `nodes/proxy`. Отдельной строки об этом обрыве в audit.log нет, поэтому в выжимке он записан в поле `note`, а не как второй объект аудита. В под команда не попала.

4. Создание RoleBinding с правами cluster-admin:
   - Кто: `minikube-user`.
   - К чему привело: в `secure-ops` создан `escalate-binding`, код 201. Subject — `ServiceAccount monitoring`, roleRef — `ClusterRole cluster-admin`. Это RoleBinding, не ClusterRoleBinding, поэтому права действуют внутри `secure-ops`, а не на весь кластер. До привязки учётка секреты читать не могла. После неё в своём namespace она получает права cluster-admin, включая секреты и привилегированные поды.
   - В теле аудита roleRef нет. Правило `RequestResponse` в политике записано на `roles` и `rolebindings` группы `""`, а объект лежит в `rbac.authorization.k8s.io`. Сработало общее правило `Metadata`, и состав привязки в лог не попал. Факт `cluster-admin` виден в самом RoleBinding, не в audit.log.

5. Удаление audit-policy.yaml:
   - Кто: запрос не отправлялся.
   - Возможные последствия: `kubectl delete -f /etc/kubernetes/audit-policy.yaml --as=admin` завершился на клиенте с `the path does not exist`. Файла по этому пути на машине, где запущен kubectl, нет, поэтому в audit.log нет ни delete, ни пользователя `admin`. Если бы файл открылся, команда всё равно не сняла бы политику аудита: это файл, который apiserver читает при старте, а не объект API.

## Вывод

За серию отвечает `minikube-user`. Вредоносными выглядят три успешных действия: список секретов `kube-system`, привилегированный под и RoleBinding на `cluster-admin` для сервисного аккаунта. `exec` в CoreDNS API тоже разрешил. Попытка учётки `monitoring` прочитать секреты до этой привязки отклонена, это как раз работающий запрет.

Компрометация кластера здесь — выдача `cluster-admin` служебной учётке и запуск привилегированного пода. Права от RoleBinding ограничены namespace `secure-ops`, но для этой учётки это уже полный доступ к своему namespace, включая секреты.

Ошибка RBAC в том, что администратор может одной командой привязать `cluster-admin` к сервисному аккаунту, и никто этот шаг не подтверждает. Отдельная дыра политики аудита: привязка RBAC пишется без тела запроса, поэтому по логу не видно, какую роль выдали.
