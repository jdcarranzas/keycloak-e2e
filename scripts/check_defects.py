"""Fails if the registry of defects, the strict expected failures and the README disagree (KC-11).

Usage: python scripts/check_defects.py [DEFECTOS.md expected-failures.tsv README.md]

- Every defect id of expected-failures.tsv is the id (first cell) of a row of docs/DEFECTOS.md.
- Every row that says "fallo esperado" has its id in expected-failures.tsv.
- The open defects (rows of sections 1 and 3) are as many as the header of DEFECTOS.md and the README say.
"""

import re
import sys
from pathlib import Path

ID = re.compile(r"\| *((?:D|KC)\d+-[A-Z]+\d+)\b")
HEADER = re.compile(r"\*\*Abiertos: (\d+)\*\* · (\d+) de Keycloak y (\d+) ")
README = re.compile(r"\*\*(\d+) known open defects\*\*: (\d+) in Keycloak and (\d+) ")


def problems(registry: str, expected: str, readme: str) -> list[str]:
    section, rows, count = "", {}, {"1": 0, "3": 0}
    for line in registry.splitlines():
        if line.startswith("## "):
            section = line[3:4]
        elif found := ID.match(line):
            rows[found.group(1)] = line
            if section in count:
                count[section] += 1
    listed = {line.split("\t")[1] for line in expected.splitlines() if line and not line.startswith("#")}
    marked = {i for i, line in rows.items() if "fallo esperado" in line.lower()}
    out = [f"{i}: in expected-failures.tsv, without a row in DEFECTOS.md" for i in sorted(listed - rows.keys())]
    out += [
        f'{i}: its row says "fallo esperado", but it is not in expected-failures.tsv' for i in sorted(marked - listed)
    ]
    want = (count["1"] + count["3"], count["1"], count["3"])
    for name, text, pattern in (("DEFECTOS.md header", registry, HEADER), ("README.md", readme, README)):
        found = pattern.search(text)
        said = tuple(map(int, found.groups())) if found else None
        if said != want:
            out.append(f"{name}: open defects (total, Keycloak, other) are {said}, but the tables have {want}")
    return out


if __name__ == "__main__":
    reg = "**Abiertos: 1** · 1 de Keycloak y 0 de\n## 1. K\n| D1-H1 | fallo esperado |\n## 4. V\n| D1-H2 | x |"
    ok = "**1 known open defects**: 1 in Keycloak and 0 elsewhere"
    assert problems(reg, "# note\ns\tD1-H1\tT1", ok) == []
    assert len(problems(reg, "s\tD1-H9\tT1", ok.replace("1 in", "2 in"))) == 3
    paths = sys.argv[1:] or ["docs/DEFECTOS.md", "verification/expected-failures.tsv", "README.md"]
    errors = problems(*(Path(p).read_text(encoding="utf-8") for p in paths))
    print("\n".join(errors) or "check_defects: OK")
    sys.exit(1 if errors else 0)
