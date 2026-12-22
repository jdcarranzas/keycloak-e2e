"""Writes metrics.extra.json (STANDARD §9, KC-06): OPA policies, alerts and cases per level of `just test` / `regression`.

Usage: python platform/tests/metrics_extra.py NEGATIVE_CHECKS   (number of negative checks regression ran and saw fail)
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


def main(negatives: int) -> None:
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
    }
    # In CI, `test` runs in another job and its report is not here: leave the count out instead of publishing a false 0.
    if (contract := junit_cases("reports/junit-contract.xml")) is not None:
        extra["cases_by_level"]["contract_consumer_d2"] = contract
    evals = [
        {"name": "alerts_with_firing_case", "value": extra["alerts"]["with_firing_case"], "dataset": "promtool"},
        {"name": "opa_deny_rules", "value": extra["policies"]["deny_rules"], "dataset": "terraform plan dev+prod"},
    ]
    Path("metrics.extra.json").write_text(
        json.dumps({"evals": evals, "extra": extra}, indent=2) + "\n", encoding="utf-8"
    )


if __name__ == "__main__":
    main(int(sys.argv[1]))
