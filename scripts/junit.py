"""Merges JUnit reports into one and enforces the strict expected failures (KC-06).

Usage: python scripts/junit.py OUT.xml IN.xml [IN.xml ...]

- OUT gets one flat <testsuites> with every leaf <testsuite> (ci-standard's `metrics` counts their `tests`).
- verification/expected-failures.tsv lists known FAILs (docs/DEFECTOS.md). A listed case that fails is written as
  <skipped message="expected failure H-n">; one that passes or is missing is an error, like any unexpected failure.
Exit 1 if an input is missing, a case fails unexpectedly, or an expected failure did not fail.
"""

import sys
import xml.etree.ElementTree as ET
from pathlib import Path

EXPECTED = Path("verification/expected-failures.tsv")


def expected() -> dict[str, str]:
    rows = [line.split("\t", 1) for line in EXPECTED.read_text(encoding="utf-8").splitlines()]
    return {prefix.strip(): defect for defect, prefix in (r for r in rows if len(r) == 2 and not r[0].startswith("#"))}


def leaf_suites(root: ET.Element) -> list[ET.Element]:
    suites = [root] if root.tag == "testsuite" else list(root.iter("testsuite"))
    return [s for s in suites if s.find("testcase") is not None or not s.findall("testsuite")]


def main(out: str, inputs: list[str]) -> int:
    known, seen, errors = expected(), set(), []
    merged = ET.Element("testsuites")
    for name in inputs:
        if not Path(name).is_file():
            errors.append(f"{name}: report not found")
            continue
        for suite in leaf_suites(ET.parse(name).getroot()):
            for case in suite.findall("testcase"):
                failed = case.find("failure") is not None or case.find("error") is not None
                defect = next((d for p, d in known.items() if case.get("name", "").startswith(p)), None)
                if defect:
                    seen.add(defect)
                    if failed:
                        for child in case.findall("failure") + case.findall("error"):
                            case.remove(child)
                        ET.SubElement(case, "skipped", message=f"expected failure {defect} (docs/DEFECTOS.md)")
                    else:
                        errors.append(f"{defect} now passes: {case.get('name')} (review docs/DEFECTOS.md)")
                elif failed:
                    errors.append(f"FAIL {suite.get('name')}: {case.get('name')}")
            cases = suite.findall("testcase")
            suite.set("tests", str(len(cases)))
            suite.set("failures", str(sum(c.find("failure") is not None for c in cases)))
            suite.set("skipped", str(sum(c.find("skipped") is not None for c in cases)))
            merged.append(suite)
    errors += [f"{d}: expected failure not found in the reports" for d in set(known.values()) - seen]
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    ET.ElementTree(merged).write(out, encoding="utf-8", xml_declaration=True)
    total = sum(int(s.get("tests", 0)) for s in merged)
    print(
        "\n".join(errors) or f"junit: {total} cases in {len(merged)} suites, {len(seen)} expected failure(s) -> {out}"
    )
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2:]))
