"""Writes metrics.extra.json (STANDARD §9): what this run checked, the published results per level, and the deployment graph.

Usage: python platform/tests/metrics_extra.py NEGATIVE_CHECKS PLAN.json
NEGATIVE_CHECKS: negative checks regression ran and saw fail. PLAN.json: `terraform show -json` of the prod plan.
The results on 26.8.4 are not measured here: they are read from README.md, docs/DEFECTOS.md and evidence/gameday/ (KC-18).
"""

import json
import sys
import re
import xml.etree.ElementTree as ET
from pathlib import Path

import yaml

P = Path("platform/observability/prometheus")


def junit_cases(path: str) -> int | None:
    file = Path(path)
    if not file.is_file():
        return None
    root = ET.parse(file).getroot()
    return sum(len(s.findall("testcase")) for s in ([root] if root.tag == "testsuite" else root.iter("testsuite")))


def graph(plan: dict) -> dict[str, list[dict]]:
    """Containers and connections of the plan: who names whom in its configuration (env) or its uploaded files."""
    found = [r["change"]["after"] for r in plan["resource_changes"] if r["type"] == "docker_container"]
    prefix = next(c["name"] for c in found if c["name"].endswith("-lb")).removesuffix("lb")
    alias = {
        a: c["name"] for c in found for n in c["networks_advanced"] for a in [c["name"], *(n.get("aliases") or [])]
    }
    nodes, edges = [], []
    for container in sorted(found, key=lambda c: c["name"]):
        tier = next(x["value"] for x in container["labels"] if x["label"] == "tier")
        label = {"edge": "HAProxy", "compute": "Keycloak", "data": "PostgreSQL"}.get(tier, tier)
        number = container["name"].rsplit("-", 1)[-1]
        node = {
            "id": container["name"].removeprefix(prefix),
            "label": f"{label} {number}" if number.isdigit() else label,
        }
        nodes.append(node | ({"main": True} if tier == "compute" else {}))
        files = "\n".join(u["content"] or "" for u in container.get("upload") or [])
        env = "\n".join(container.get("env") or [])
        for name, target in sorted(alias.items()):
            # host:port only, so that a password or a comment never counts as a connection
            port = re.search(rf"(?:^\s*server \S+ |//){re.escape(name)}:(\d+)", f"{files}\n{env}", re.M)
            if port and target != container["name"]:
                kind = "HTTP" if tier == "edge" else "JDBC"
                edges.append({"from": node["id"], "to": target.removeprefix(prefix), "label": f"{kind} :{port[1]}"})
    return {"nodes": nodes, "edges": edges}


def published_results() -> dict:
    readme = Path("README.md").read_text(encoding="utf-8")
    levels = re.findall(r"^\| (System|Integration|Component) \(KC-\d+\) \|[^|]*\| (\d+) \| (\d+) \|", readme, re.M)
    quality = re.findall(r"^\| (QS-[^|]+) \|[^|]*\| \**(PASS|FAIL)\** \|$", readme, re.M)
    defects = re.search(r"\*\*(\d+) known open defects\*\*: (\d+) in Keycloak", readme)
    drills = {}
    for file in sorted(Path("evidence/gameday").glob("*.json")):
        drill = json.loads(file.read_text(encoding="utf-8"))
        drills[drill["scenario"]] = {
            "date": drill["date"],
            "runs": drill["conditions"]["runs"],
            "series": file.as_posix(),
            **{k: drill["summary"][k] for k in ("verdict", "detection_s", "recovery_s")},
        }
    if len(levels) != 3 or not quality or not defects or not drills:
        raise SystemExit("metrics_extra: README.md or evidence/gameday/ does not have the expected results")
    return {
        "keycloak_version": "26.8.4",
        "cases": {name.lower(): {"pass": int(ok), "expected_failures": int(known)} for name, ok, known in levels},
        "quality_scenarios": [{"name": name, "verdict": verdict} for name, verdict in quality],
        "open_defects": {"total": int(defects[1]), "keycloak": int(defects[2])},
        "gameday": drills,
    }


def main(negatives: int, plan: str) -> None:
    rego = Path("platform/terraform/policy/docker.rego").read_text(encoding="utf-8")
    rego_tests = Path("platform/terraform/policy/docker_test.rego").read_text(encoding="utf-8")
    groups = yaml.safe_load((P / "rules/slo-alertas.yml").read_text(encoding="utf-8"))["groups"]
    alerts = [r for g in groups for r in g["rules"] if "alert" in r]
    tests = yaml.safe_load((P / "tests/slo-alertas.test.yml").read_text(encoding="utf-8"))["tests"]
    alert_cases = [c for t in tests for c in t.get("alert_rule_test", [])]
    fired = {c["alertname"] for c in alert_cases if c.get("exp_alerts")}
    extra = {
        "policies": {
            "deny_rules": len(re.findall(r"^deny contains", rego, re.M)),
            "unit_tests": len(re.findall(r"^test_\w+ if", rego_tests, re.M)),
            "plans_checked": ["dev", "prod"],
        },
        "alerts": {
            "total": len(alerts),
            "with_firing_case": len(fired & {a["alert"] for a in alerts}),
            "by_severity": {s: sum(a["labels"]["severity"] == s for a in alerts) for s in ("critical", "warning")},
        },
        "cases_by_level": {
            "policy_unit": len(re.findall(r"^test_\w+ if", rego_tests, re.M)),
            "alert_unit": {
                "scenarios": len(tests),
                "alert_cases": len(alert_cases),
                "expr_cases": sum(len(t.get("promql_expr_test", [])) for t in tests),
            },
            "regression_negative": negatives,
        },
        "published_results": published_results(),
    }
    # In CI, `test` runs in another job and its report is not here: leave the count out instead of publishing a false 0.
    if (contract := junit_cases("reports/junit-contract.xml")) is not None:
        extra["cases_by_level"]["contract_consumer_d2"] = contract
    deployment = graph(json.loads(Path(plan).read_text(encoding="utf-8")))
    if len(deployment["nodes"]) != 4 or len(deployment["edges"]) != 4:
        raise SystemExit(
            f"metrics_extra: unexpected graph, 2 replicas, a load balancer and a database expected: {deployment}"
        )
    evals = [
        {"name": "alerts_with_firing_case", "value": extra["alerts"]["with_firing_case"], "dataset": "promtool"},
        {"name": "opa_deny_rules", "value": extra["policies"]["deny_rules"], "dataset": "terraform plan dev+prod"},
    ]
    Path("metrics.extra.json").write_text(
        json.dumps({"evals": evals, "graph": deployment, "extra": extra}, indent=2) + "\n", encoding="utf-8"
    )


if __name__ == "__main__":
    main(int(sys.argv[1]), sys.argv[2])
