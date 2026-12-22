"""Stops `just verify-system` before `terraform apply` if the plan is not only the creation of keycloak-verify-* (R2).

Usage: python plan_guard.py PLAN.json     (`terraform show -json` of the plan). Exit 1 with the offending changes.
"""

import json
import sys

PREFIX = "keycloak-verify-"
NAMED = {"docker_container", "docker_network", "docker_volume"}  # images are only read: keep_locally = true


def problems(plan: dict) -> list[str]:
    changes = plan.get("resource_changes", [])
    errors = [] if changes else ["the plan has no resources"]
    for change in changes:
        actions, name = change["change"]["actions"], (change["change"].get("after") or {}).get("name", "")
        if actions != ["create"]:
            errors.append(f"{change['address']}: actions {actions}, only create is allowed")
        if change["type"] in NAMED and not name.startswith(PREFIX):
            errors.append(f"{change['address']}: name '{name}' does not start with {PREFIX}")
        if change["type"] not in NAMED | {"docker_image"}:
            errors.append(f"{change['address']}: unexpected type {change['type']}")
    return errors


def self_test() -> None:
    def plan(kind: str, name: str, *actions: str) -> dict:
        return {
            "resource_changes": [
                {"address": "x", "type": kind, "change": {"actions": list(actions), "after": {"name": name}}}
            ]
        }

    assert not problems(plan("docker_volume", "keycloak-verify-prod-pgdata", "create"))
    assert problems(plan("docker_volume", "keycloak-prod-pgdata", "create"))
    assert problems(plan("docker_container", "keycloak-verify-prod-lb", "delete", "create"))
    assert problems({"resource_changes": []})


if __name__ == "__main__":
    self_test()
    with open(sys.argv[1], encoding="utf-8") as file:
        content = json.load(file)
    for item in content.get("resource_changes", []):
        after = item["change"].get("after") or {}
        print(f"plan: {'/'.join(item['change']['actions'])} {item['type']} {after.get('name', '')}")
    found = problems(content)
    print("\n".join(f"plan guard: {p}" for p in found) or "plan guard: ok, it only creates keycloak-verify-*")
    sys.exit(1 if found else 0)
