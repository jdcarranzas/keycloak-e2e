"""Every alert in the Prometheus rules has at least one promtool case that fires it (KC-06).

Usage: python platform/tests/alert_coverage.py RULES.yml TESTS.yml JUNIT_OUT.xml
Writes one JUnit testcase per alert; exit 1 if an alert has no case with a non-empty exp_alerts.
"""

import sys
import xml.etree.ElementTree as ET

import yaml


def alerts(rules_path: str) -> list[str]:
    groups = yaml.safe_load(open(rules_path, encoding="utf-8"))["groups"]
    return [r["alert"] for g in groups for r in g["rules"] if "alert" in r]


def firing_cases(tests_path: str) -> dict[str, int]:
    count: dict[str, int] = {}
    for group in yaml.safe_load(open(tests_path, encoding="utf-8"))["tests"]:
        for case in group.get("alert_rule_test", []):
            if case.get("exp_alerts"):
                count[case["alertname"]] = count.get(case["alertname"], 0) + 1
    return count


def main(rules_path: str, tests_path: str, out: str) -> int:
    names, fired = alerts(rules_path), firing_cases(tests_path)
    suite = ET.Element("testsuite", name="alert-coverage", tests=str(len(names)))
    missing = [n for n in names if n not in fired]
    for name in names:
        case = ET.SubElement(suite, "testcase", classname="alert-coverage", name=f"{name} fires in a promtool case")
        if name in missing:
            ET.SubElement(case, "failure", message=f"{name}: no alert_rule_test with exp_alerts")
    suite.set("failures", str(len(missing)))
    ET.ElementTree(suite).write(out, encoding="utf-8", xml_declaration=True)
    for name in missing:
        print(f"alert without a firing case: {name}")
    print(f"alert coverage: {len(names) - len(missing)}/{len(names)} alerts fire in at least one case")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
