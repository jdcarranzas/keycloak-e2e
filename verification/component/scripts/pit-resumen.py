# Pyright exceptions (KC-05), imported delivery script kept as is:
#   reportArgumentType: values come from parsed files (XML attributes, JSON) or library stubs stricter than the runtime (python-pptx sizes, selenium Service).
#   reportOptionalMemberAccess: a missing regex match or XML node means malformed input, and the crash is the intended error.
# pyright: reportArgumentType=false, reportOptionalMemberAccess=false
"""REQ-07 · Resume un mutations.xml de PIT por clase, separando métodos dentro y fuera del alcance.
Uso: python -I verification/component/scripts/pit-resumen.py <mutations.xml>"""

import sys
import collections
import xml.etree.ElementTree as ET

# Métodos bajo contrato (REQ-03/REQ-04). El resto de cada clase queda fuera del alcance.
ALCANCE = {
    "OrganizationMemberValidator": None,  # toda la clase
    "OrganizationResource": {"<init>", "get", "delete", "update"},
    "OrganizationsResource": {"<init>", "create", "get"},
}

rows = []
for m in ET.parse(sys.argv[1]).getroot().iter("mutation"):
    cls = m.findtext("mutatedClass").rsplit(".", 1)[-1]
    meth = m.findtext("mutatedMethod")
    scope = ALCANCE.get(cls)
    inside = scope is None or meth in scope
    rows.append(
        dict(
            cls=cls,
            meth=meth,
            line=int(m.findtext("lineNumber")),
            status=m.get("status"),
            mutator=m.findtext("mutator").rsplit(".", 1)[-1],
            desc=m.findtext("description"),
            # With fullMutationMatrix (KC-10) PIT lists every test that kills the mutant, separated by "|".
            killers=[k for k in (m.findtext("killingTests") or m.findtext("killingTest") or "").split("|") if k],
            inside=inside,
        )
    )


def score(rs):
    k = sum(r["status"] in ("KILLED", "TIMED_OUT", "MEMORY_ERROR") for r in rs)
    return k, len(rs)


print("| Clase | Alcance | Mutantes | Muertos | Sobreviven | Sin cobertura | Mutation score |")
print("|---|---|---|---|---|---|---|")
for cls in ALCANCE:
    for inside in (True, False):
        rs = [r for r in rows if r["cls"] == cls and r["inside"] == inside]
        if not rs:
            continue
        k, n = score(rs)
        s = sum(r["status"] == "SURVIVED" for r in rs)
        nc = sum(r["status"] == "NO_COVERAGE" for r in rs)
        print(f"| {cls} | {'dentro' if inside else 'fuera'} | {n} | {k} | {s} | {nc} | {100 * k // n if n else 0}% |")
ins = [r for r in rows if r["inside"]]
k, n = score(ins)
print(f"\nTOTAL dentro del alcance: {k}/{n} = {100 * k / n:.1f}%   ·   TOTAL general: {score(rows)[0]}/{len(rows)}")
# Tests written for 26.8.4 (KC-10): the same figure without them, comparable with the delivery.
NUEVOS = "OrganizationsResourceAliasTest"
if any(NUEVOS in k for r in rows for k in r["killers"]):
    solo = [r for r in ins if r["killers"] and all(NUEVOS in k for k in r["killers"])]
    print(f"Con los tests originales, sin {NUEVOS}: {k - len(solo)}/{n} = {100 * (k - len(solo)) / n:.1f}%")
print("\n## Mutantes NO muertos dentro del alcance")
for r in sorted(ins, key=lambda r: (r["cls"], r["line"])):
    if r["status"] not in ("KILLED", "TIMED_OUT", "MEMORY_ERROR"):
        print(f"- {r['cls']}.{r['meth']} línea {r['line']} · {r['status']} · {r['mutator']} · {r['desc']}")
print("\n## Mutantes fuera del alcance (resumen por método)")
c = collections.Counter((r["cls"], r["meth"], r["status"]) for r in rows if not r["inside"])
for (cls, meth, st), n in sorted(c.items()):
    print(f"- {cls}.{meth}: {n} {st}")
