"""Stops `just verify-system` before `terraform apply` if the plan is not only the creation of keycloak-verify-* (R2).

Usage: python plan_guard.py PLAN.json [--replicas]     (`terraform show -json` of the plan). Exit 1 with the offending changes.
--replicas (QS-4, KC-12): over a deployed system, the plan must replace the two Keycloak replicas and touch nothing else.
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


def replica_problems(plan: dict) -> list[str]:
    changed = [c for c in plan.get("resource_changes", []) if c["change"]["actions"] != ["no-op"]]
    errors, replaced = [], set()
    for item in changed:
        change = item["change"]
        names = {(change.get(side) or {}).get("name", "") for side in ("before", "after")}
        if (
            item["type"] == "docker_container"
            and sorted(change["actions"]) == ["create", "delete"]
            and names in ({f"{PREFIX}prod-keycloak-1"}, {f"{PREFIX}prod-keycloak-2"})
        ):
            replaced |= names
        else:
            errors.append(f"{item['address']}: {change['actions']} {sorted(names)} is not the replacement of a replica")
    return errors + ([] if len(replaced) == 2 else [f"it had to replace both replicas, not {sorted(replaced)}"])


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

    def replace(kind: str, *names: str, actions: tuple[str, ...] = ("delete", "create")) -> dict:
        return {
            "resource_changes": [
                {
                    "address": n,
                    "type": kind,
                    "change": {"actions": list(actions), "before": {"name": n}, "after": {"name": n}},
                }
                for n in names
            ]
        }

    both = [f"{PREFIX}prod-keycloak-{n}" for n in (1, 2)]
    assert not replica_problems(replace("docker_container", *both))
    assert replica_problems(replace("docker_container", both[0]))
    assert replica_problems(replace("docker_container", *both, "keycloak-verify-prod-lb"))
    assert replica_problems(replace("docker_container", *both, "keycloak-verify-prod-postgres"))
    assert replica_problems(replace("docker_container", "keycloak-prod-keycloak-1", "keycloak-prod-keycloak-2"))
    assert replica_problems(replace("docker_container", *both, actions=("update",)))
    assert replica_problems(replace("docker_volume", *both))


if __name__ == "__main__":
    self_test()
    with open(sys.argv[1], encoding="utf-8") as file:
        content = json.load(file)
    for item in content.get("resource_changes", []):
        after = item["change"].get("after") or {}
        print(f"plan: {'/'.join(item['change']['actions'])} {item['type']} {after.get('name', '')}")
    replicas = "--replicas" in sys.argv
    found = replica_problems(content) if replicas else problems(content)
    ok = "it only replaces the two replicas" if replicas else "it only creates keycloak-verify-*"
    print("\n".join(f"plan guard: {p}" for p in found) or f"plan guard: ok, {ok}")
    sys.exit(1 if found else 0)
