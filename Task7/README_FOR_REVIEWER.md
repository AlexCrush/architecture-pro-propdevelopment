# Task7. PodSecurity и Gatekeeper

Namespace `audit-zone` помечен `pod-security.kubernetes.io/enforce=restricted`. Три манифеста в `insecure-manifests/` нарушают этот уровень: `privileged: true`, volume `hostPath`, запуск от UID 0. Исправленные поды в `secure-manifests/` запускают nginx от UID 101, с `runAsNonRoot`, `readOnlyRootFilesystem`, `seccomp` RuntimeDefault и `capabilities.drop: ALL`. Каталоги, куда nginx пишет, смонтированы как `emptyDir`.

Gatekeeper ограничен namespace `audit-zone`. На весь кластер те же правила сломали бы системные поды. Правил четыре, файлов шаблонов в условии три, поэтому `readOnlyRootFilesystem` проверяется в `gatekeeper/constraint-templates/runasnonroot.yaml` вместе с `runAsNonRoot` и запретом UID 0.

`audit-policy.yaml` — политика аудита apiserver. `secrets` в правило `RequestResponse` не входят: иначе в журнал попало бы содержимое секрета. Для секретов остаётся общее правило `Metadata`: видно, кто и к какому секрету обратился, без тела. `rolebindings` указаны в группе `rbac.authorization.k8s.io`, чтобы в лог попадало тело привязки.

Проверка на кластере, где включён PodSecurity:

```bash
./verify/verify-admission.sh
./verify/validate-security.sh
```

`verify-admission.sh` использует `kubectl apply --dry-run=server`: admission вызывается, объекты не сохраняются. Небезопасные поды должны получить отказ, безопасные — принятие. Если кластер недоступен, скрипт завершается с ошибкой и не считает это блокировкой небезопасного пода.
