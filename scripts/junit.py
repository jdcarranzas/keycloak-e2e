"""Merges JUnit reports into one and enforces the strict expected failures (KC-06).

Usage: python scripts/junit.py --suite SUITE OUT.xml IN.xml [IN.xml ...]

- OUT gets one flat <testsuites> with every leaf <testsuite> (ci-standard's `metrics` counts their `tests`).
- verification/expected-failures.tsv lists known FAILs (docs/DEFECTOS.md) per suite; only SUITE's lines apply. A listed case that fails is written as
  <skipped message="expected failure H-n">; one that passes or is missing is an error, like any unexpected failure.
Exit 1 if an input is missing, a case fails unexpectedly, or an expected failure did not fail.
"""

import sys
import xml.etree.ElementTree as ET
from pathlib import Path

EXPECTED = Path("verification/expected-failures.tsv")


def expected(suite: str) -> dict[str, str]:
    lines = [line for line in EXPECTED.read_text(encoding="utf-8").splitlines() if line and not line.startswith("#")]
    rows = [line.split("\t", 2) for line in lines]
    return {prefix.strip(): defect for name, defect, prefix in rows if name == suite}


def leaf_suites(root: ET.Element) -> list[ET.Element]:
    suites = [root] if root.tag == "testsuite" else list(root.iter("testsuite"))
    return [s for s in suites if s.find("testcase") is not None or not s.findall("testsuite")]


def main(suite_name: str, out: str, inputs: list[str]) -> int:
    known, seen, errors = expected(suite_name), set(), []
    merged = ET.Element("testsuites")
    for name in inputs:
        if not Path(name).is_file():
            errors.append(f"{name}: report not found")
            continue
        for suite in leaf_suites(ET.parse(name).getroot()):
            for case in suite.findall("testcase"):
                failed = case.find("failure") is not None or case.find("error") is not None
                prefix = next((p for p in known if case.get("name", "").startswith(p)), None)
                if prefix:
                    defect = known[prefix]
                    seen.add(prefix)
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
    errors += [f"{d}: expected failure not found in the reports: {p}" for p, d in known.items() if p not in seen]
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    ET.ElementTree(merged).write(out, encoding="utf-8", xml_declaration=True)
    total = sum(int(s.get("tests", 0)) for s in merged)
    print(
        "\n".join(errors) or f"junit: {total} cases in {len(merged)} suites, {len(seen)} expected failure(s) -> {out}"
    )
    return 1 if errors else 0


if __name__ == "__main__":
    if len(sys.argv) < 5 or sys.argv[1] != "--suite":
        sys.exit(__doc__)
    sys.exit(main(sys.argv[2], sys.argv[3], sys.argv[4:]))
