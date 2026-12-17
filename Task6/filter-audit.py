#!/usr/bin/env python3
"""Оставляет из audit.log события симуляции инцидента.

Читает JSON Lines (как пишет kube-apiserver) и печатает JSON-массив.
Берётся только stage ResponseComplete, чтобы не дублировать RequestReceived.
"""

import json
import sys


def privileged(event):
    body = event.get("requestObject") or {}
    containers = (body.get("spec") or {}).get("containers") or []
    if any((c.get("securityContext") or {}).get("privileged") for c in containers):
        return True
    raw = (
        (body.get("metadata") or {})
        .get("annotations", {})
        .get("kubectl.kubernetes.io/last-applied-configuration", "")
    )
    return '"privileged":true' in raw.replace(" ", "")


def keep(event):
    if event.get("stage") != "ResponseComplete":
        return False
    ref = event.get("objectRef") or {}
    resource = ref.get("resource")
    verb = event.get("verb")
    user = (event.get("user") or {}).get("username") or ""
    impersonated = bool((event.get("impersonatedUser") or {}).get("username"))
    human = impersonated or not user.startswith("system:")
    if resource == "secrets" and verb in ("get", "list") and human:
        return True
    if resource == "pods" and ref.get("subresource") == "exec" and human:
        return True
    if resource == "pods" and verb == "create" and not ref.get("subresource") and privileged(event):
        # system:* поднимает служебные поды вроде CNI, это не симуляция.
        return not user.startswith("system:")
    if resource == "rolebindings" and verb == "create" and human:
        # RoleBinding аддонов в kube-system и ingress-nginx создаёт сам старт кластера.
        return ref.get("namespace") not in ("kube-system", "ingress-nginx")
    uri = event.get("requestURI") or ""
    if "audit-policy" in uri or "audit-policy" in (ref.get("name") or ""):
        return True
    return False


def slim(event):
    ref = event.get("objectRef") or {}
    notes = event.get("annotations") or {}
    item = {
        "timestamp": event.get("requestReceivedTimestamp"),
        "user": (event.get("user") or {}).get("username"),
        "impersonatedUser": (event.get("impersonatedUser") or {}).get("username"),
        "verb": event.get("verb"),
        "group": ref.get("apiGroup") or "",
        "resource": ref.get("resource"),
        "subresource": ref.get("subresource"),
        "namespace": ref.get("namespace"),
        "name": ref.get("name"),
        "code": (event.get("responseStatus") or {}).get("code"),
        "uri": event.get("requestURI"),
        "decision": notes.get("authorization.k8s.io/decision"),
    }
    if ref.get("resource") == "pods" and event.get("verb") == "create" and not ref.get("subresource"):
        item["privileged"] = privileged(event)
    if ref.get("subresource") == "exec" and item["code"] == 101:
        item["commandCompleted"] = False
        item["note"] = (
            "Код 101 и decision=allow разрешают только открыть поток exec. "
            "Это не выполнение команды в контейнере. "
            "Обрыв потока на kubelet в audit.log отдельной записью не появляется: "
            "kubectl получает Forbidden для kube-apiserver-kubelet-client на nodes/proxy уже после 101."
        )
    return item


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "audit.log"
    found = []
    with open(path) as handle:
        for line in handle:
            line = line.strip()
            if not line:
                continue
            event = json.loads(line)
            if keep(event):
                found.append(slim(event))
    json.dump(found, sys.stdout, ensure_ascii=False, indent=2)
    sys.stdout.write("\n")


if __name__ == "__main__":
    main()
