"""Verdict per case of one component run: writes RUN_DIR/resumen.txt (and alcance.md for JaCoCo and PIT) and sets the exit code (KC-10).

Usage: python scripts/veredictos.py RUN_DIR TIER [TIER ...]
Same rules as run-tests.ps1 (REQ-06). ERROR: a tier without verdicts, a case that was skipped or raised something unexpected, a
repeated or missing id, a process that failed with no FAIL to explain it. Exit: 0 = all PASS, 1 = a FAIL, 2 = an ERROR.
"""

import re
import subprocess
import sys
import xml.etree.ElementTree as ET
from collections import Counter
from pathlib import Path

ID = re.compile(r"(?:EP|EX|BV|DT|ST)-\d+\.\d+(?!\.)")
CLASSES = {
    "logica": ["OrganizationMemberValidatorTest"],
    "api": ["OrganizationsResourceTest", "OrganizationResourceTest", "OrganizationsResourceAliasTest"],
}
GROUP = {"datos": "datos", "logica": "java", "api": "java", "ui": "ui"}
Verdict = tuple[str, str, str]  # verdict, id, description


def verdict(kind: str, name: str) -> Verdict:
    found = ID.search(name)
    return (kind, found.group(0), name[found.end() :].strip()) if found else ("ERROR", "SIN-ID", name.strip())


def from_junit(report: Path) -> list[Verdict]:
    if not report.is_file():
        return [("ERROR", "SIN-ID", f"no hay reporte {report.name} en esta corrida")]
    out = []
    for case in ET.parse(report).getroot().iter("testcase"):
        kind = "FAIL" if case.find("failure") is not None else "PASS"
        if case.find("error") is not None or case.find("skipped") is not None:
            kind = "ERROR"
        out.append(verdict(kind, case.get("name", "")))
    return out


def from_sql(log: Path) -> list[Verdict]:
    out = []
    for line in log.read_text(encoding="utf-8").splitlines() if log.is_file() else []:
        found = re.match(r"(PASS|FAIL) (.+?)( \[.*\]|: esperado .*)?$", line)
        if found:
            out.append(verdict(found.group(1), found.group(2)))
        elif re.search(r"could not translate host name|Connection refused|connection to server", line) or (
            "ERROR:" in line and "RESUMEN" not in line
        ):
            out.append(("ERROR", "SIN-ID", line.strip()))
    return out


def collect(run: Path, tier: str) -> list[Verdict]:
    if tier == "datos":
        return from_sql(run / "datos.log")
    if tier == "ui":
        return from_junit(run / "ui-junit.xml")
    found = []
    for name in CLASSES[tier]:
        reports = sorted((run / "surefire").glob(f"TEST-*.{name}.xml"))
        found += from_junit(reports[0] if reports else run / f"TEST-{name}.xml")
    return found


def exit_code(run: Path, name: str) -> int:
    file = run / f"{name}.exit"
    return int(file.read_text()) if file.is_file() else 2


def order(row: Verdict) -> tuple[str, int, int]:
    numbers = re.match(r"(\w+)-(\d+)\.(\d+)", row[1])
    return (numbers.group(1), int(numbers.group(2)), int(numbers.group(3))) if numbers else ("", 0, 0)


def main(run: Path, tiers: list[str]) -> int:
    by_tier = {t: collect(run, t) for t in tiers if t != "pit"}
    for tier, rows in by_tier.items():
        if not rows:
            rows.append(("ERROR", "SIN-ID", "el tier no produjo ningún veredicto"))
        same_process = [r for t, rs in by_tier.items() if GROUP[t] == GROUP[tier] for r in rs]
        code = exit_code(run, GROUP[tier])
        if code and all(kind == "PASS" for kind, _, _ in same_process):
            rows.append(("ERROR", "SIN-ID", f"el proceso terminó con {code} sin ningún FAIL que lo explique"))
    ids = Counter(i for rows in by_tier.values() for _, i, _ in rows if i != "SIN-ID")
    extra = [("ERROR", i, f"ID repetido ({n} veces)") for i, n in ids.items() if n > 1]
    scope = []
    if any(GROUP.get(t) == "java" for t in tiers) or "pit" in tiers:
        if exit_code(run, "origen"):
            extra.append(
                ("ERROR", "SIN-ID", "Maven usó artefactos que no son del release oficial: ver origen-maven.txt")
            )
    for name, script, report, wanted in (
        ("JaCoCo", "jacoco-alcance.py", run / "jacoco" / "jacoco.xml", {"logica", "api"} <= set(tiers)),
        ("PIT", "pit-resumen.py", run / "pit" / "mutations.xml", "pit" in tiers),
    ):
        if not wanted:
            continue
        done = subprocess.run(
            [sys.executable, "-I", str(Path(__file__).with_name(script)), str(report)], capture_output=True, text=True
        )
        scope.append(f"## {name}\n\n{done.stdout}")
        if done.returncode or (name == "PIT" and exit_code(run, "pit")):
            extra.append(("ERROR", "SIN-ID", f"{name} no produjo su reporte"))
    if extra:
        by_tier["corrida"] = extra
    lines = [f"# Componente - corrida {run.name} - tiers: {', '.join(tiers)}"]
    for tier, rows in by_tier.items():
        kinds = Counter(kind for kind, _, _ in rows)
        lines += ["", f"=== Tier {tier}: {kinds['PASS']} PASS, {kinds['FAIL']} FAIL, {kinds['ERROR']} ERROR"]
        lines += [" ".join(row) for row in sorted(rows, key=order)]
    total = Counter(kind for rows in by_tier.values() for kind, _, _ in rows)
    code = 2 if total["ERROR"] else 1 if total["FAIL"] else 0
    lines += [
        "",
        f"=== RESUMEN GLOBAL: {total['PASS']} PASS, {total['FAIL']} FAIL, {total['ERROR']} ERROR - exit {code}",
    ]
    (run / "resumen.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    if scope:
        head = "Alcance: los métodos bajo contrato (REQ-03, REQ-04), no el módulo `services` completo ni la imagen publicada.\n"
        (run / "alcance.md").write_text("\n".join([head, *scope]), encoding="utf-8")
        print((run / "alcance.md").read_text(encoding="utf-8"))
    print("\n".join(line for line in lines if not line.startswith("PASS")))
    return code


if __name__ == "__main__":
    assert verdict("PASS", "DT-1.1 x")[:2] == ("PASS", "DT-1.1") and verdict("PASS", "sin id")[0] == "ERROR"
    sys.exit(main(Path(sys.argv[1]), sys.argv[2:]))
