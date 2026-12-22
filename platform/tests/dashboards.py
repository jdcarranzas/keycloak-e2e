"""Grafana dashboards: valid JSON with uid, title and panels, and every keycloak:* series they query is recorded (KC-06).

Usage: python platform/tests/dashboards.py RECORDING_RULES.yml DASHBOARD.json [...]
"""

import json
import re
import sys

import yaml


def main(rules_path: str, dashboards: list[str]) -> int:
    recorded = {r["record"] for g in yaml.safe_load(open(rules_path, encoding="utf-8"))["groups"] for r in g["rules"]}
    errors = []
    for path in dashboards:
        board = json.load(open(path, encoding="utf-8"))
        if not (board.get("uid") and board.get("title") and board.get("panels")):
            errors.append(f"{path}: uid, title and panels are required")
        panels = board.get("panels", [])
        panels += [p for row in panels for p in row.get("panels", [])]
        exprs = [t.get("expr", "") for p in panels for t in p.get("targets", [])]
        used = {m for e in exprs for m in re.findall(r"keycloak:[a-z0-9_:]+", e)}
        errors += [f"{path}: queries {name}, which no recording rule defines" for name in sorted(used - recorded)]
        print(f"{path}: {len(panels)} panels, {len(exprs)} queries, {len(used)} recorded series used")
    print("\n".join(errors) or "dashboards: ok")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2:]))
