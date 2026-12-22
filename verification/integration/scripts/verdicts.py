"""Environment verdict of one D2 suite: exit 2 if any case is ERROR, so the run is inconclusive (KC-09).

Usage: python verdicts.py SUITE MVN_EXIT RUN_DIR      (RUN_DIR/surefire/TEST-*.xml -> RUN_DIR/junit-surefire.xml)
ERROR (rules of REQ-11): the test did not reach its assertion, was skipped, has no id of the REQ-04 table, repeats an id, or the
process failed with no FAIL to explain it. FAILs are only printed here: scripts/junit.py judges them.
"""

import re
import sys
import xml.etree.ElementTree as ET
from collections import Counter
from pathlib import Path

TABLE = Path(__file__).parents[1] / "evidence" / "diseno-casos-REQ-04.md"
CASE = re.compile(r"(REQ-00|[DMIABC]\d+)[a-z]?(?=[\s\[]|$)")


def case_id(name: str) -> tuple[str, str]:
    """Id shown and id in the table: 'D14 falla: … [reset_peer]' -> ('D14[reset_peer]', 'D14')."""
    name = re.sub(r"^S2 proveedor\s+", "", name.strip())
    found = CASE.match(name)
    if not found:
        return "NO-ID", ""
    variant = re.search(r'\["?([a-z_]+)"?\]\s*$', name)
    return found.group(0) + (f"[{variant.group(1)}]" if variant else ""), found.group(1)


def main(suite: str, mvn_exit: int, folder: Path) -> int:
    table = set(re.findall(r"^\| ([DMIABC]\d+) \|", TABLE.read_text(encoding="utf-8"), re.M)) | {"REQ-00"}
    merged, lines, errors, ids = ET.Element("testsuites"), [], [], Counter()
    fails = 0
    for report in sorted((folder / "surefire").glob("TEST-*.xml")):
        root = ET.parse(report).getroot()
        merged.append(root)
        for case in root.findall("testcase"):
            name = case.get("name", "")
            shown, base = case_id(name)
            ids[shown] += 1
            verdict = "FAIL" if case.find("failure") is not None else "PASS"
            if case.find("error") is not None or case.find("skipped") is not None or base not in table:
                verdict = "ERROR"
                errors.append(f"{shown}: not run to its assertion, skipped, or not in the REQ-04 table: {name}")
            fails += verdict == "FAIL"
            lines.append(f"{verdict:5} {shown:16} {case.get('time', '')} s")
    if not lines:
        errors.append(f"no Surefire report in {folder} (see mvn.log)")
    errors += [f"{i}: repeated id" for i, n in ids.items() if n > 1]
    if mvn_exit and not fails and not errors:
        errors.append(f"mvn ended with {mvn_exit} and no FAIL explains it")
    ET.ElementTree(merged).write(folder / "junit-surefire.xml", encoding="utf-8", xml_declaration=True)
    text = "\n".join([*sorted(lines), *(f"ERROR {e}" for e in errors)])
    (folder / "verdicts.txt").write_text(text + "\n", encoding="utf-8")
    passed = sum(line.startswith("PASS") for line in lines)
    print(f"{suite}: {len(lines)} cases, {passed} PASS, {fails} FAIL, {len(errors)} ERROR")
    print("\n".join(line for line in text.splitlines() if not line.startswith("PASS")))
    return 2 if errors else 0


if __name__ == "__main__":
    assert case_id("S2 proveedor C1 listar") == ("C1", "C1") and case_id("listar C1") == ("NO-ID", "")
    assert case_id("D14 falla [reset_peer]") == ("D14[reset_peer]", "D14") and case_id("C1b x") == ("C1b", "C1")
    sys.exit(main(sys.argv[1], int(sys.argv[2]), Path(sys.argv[3])))
