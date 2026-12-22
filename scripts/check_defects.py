"""Fails if the registry of defects and the strict expected failures disagree (KC-11).

Usage: python scripts/check_defects.py [DEFECTOS.md expected-failures.tsv]

- Every defect id of expected-failures.tsv is the id (first cell) of a row of docs/DEFECTOS.md.
- Every row that says "fallo esperado" has its id in expected-failures.tsv.
"""

import re
import sys
from pathlib import Path

ID = re.compile(r"\| *((?:D|KC)\d+-[A-Z]+\d+)\b")


def problems(registry: str, expected: str) -> list[str]:
    rows = {found.group(1): line for line in registry.splitlines() if (found := ID.match(line))}
    listed = {line.split("\t")[1] for line in expected.splitlines() if line and not line.startswith("#")}
    marked = {i for i, line in rows.items() if "fallo esperado" in line.lower()}
    return [f"{i}: in expected-failures.tsv, without a row in DEFECTOS.md" for i in sorted(listed - rows.keys())] + [
        f'{i}: its row says "fallo esperado", but it is not in expected-failures.tsv' for i in sorted(marked - listed)
    ]


if __name__ == "__main__":
    assert problems("| D1-H1 | Fallo esperado |", "# note\ns\tD1-H1\tT1") == []
    assert len(problems("| D1-H1 | fallo esperado |", "s\tD1-H2\tT1")) == 2
    paths = sys.argv[1:] or ["docs/DEFECTOS.md", "verification/expected-failures.tsv"]
    errors = problems(*(Path(p).read_text(encoding="utf-8") for p in paths))
    print("\n".join(errors) or "check_defects: OK")
    sys.exit(1 if errors else 0)
