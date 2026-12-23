"""KC-13a (R9): login, discovery and JWKS every 500 ms while the database, and then a replica, goes down and comes back.

    python quality/politica/cliente.py <output folder> <container prefix>

A failure is anything but a 200 within 10 s. Writes peticiones.csv and resumen.txt. Exit: 0 measured, 3 INCONCLUSO.
"""

import os
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from collections import Counter
from pathlib import Path

out, prefix = Path(sys.argv[1]), sys.argv[2]
if not prefix.startswith("keycloak-verify-"):
    sys.exit(f"{prefix} is not a keycloak-verify-* deployment")
REALM = os.environ["URL_SISTEMA"] + "/realms/team-f"
EVERY, TIMEOUT, AFTER = 0.5, 10, 60
FORM = {"client_id": "sq-login", "grant_type": "password", "password": "Secreta-123"}
REQUESTS = {
    "login": "/protocol/openid-connect/token",
    "discovery": "/.well-known/openid-configuration",
    "jwks": "/protocol/openid-connect/certs",
}
samples: list[tuple[float, str, str, float]] = []
phase = {"name": "antes"}
running = True


def ask(kind: str, n: int, name: str) -> None:
    start = time.time()
    body = (
        urllib.parse.urlencode({**FORM, "username": f"miembro-{n % 1000 + 1:05}"}).encode() if kind == "login" else None
    )
    try:
        with urllib.request.urlopen(REALM + REQUESTS[kind], body, timeout=TIMEOUT) as response:
            response.read()
            result = str(response.status)
    except urllib.error.HTTPError as error:
        result = str(error.code)
    except Exception as error:
        result = f"none ({type(error).__name__})"
    samples.append((start, name + "," + kind, result, time.time() - start))


def client() -> None:
    n, due = 0, time.monotonic()
    while running:
        for kind in REQUESTS:
            threads.append(threading.Thread(target=ask, args=(kind, n, phase["name"])))
            threads[-1].start()
        n, due = n + 1, due + EVERY
        time.sleep(max(0, due - time.monotonic()))


def docker(action: str, container: str) -> None:
    subprocess.run(["docker", action, f"{prefix}-{container}"], check=True, capture_output=True)
    events.append(f"{time.time():.1f} {action} {container}")


def health_checks() -> None:
    """KC9-H1: what the old and the new container health check say of the same replica, with the database down."""
    ask_ready = (
        "exec 3<>/dev/tcp/127.0.0.1/9000 && "
        "printf 'GET /health/ready HTTP/1.1\\r\\nHost: x\\r\\nConnection: close\\r\\n\\r\\n' >&3 && "
    )
    old, new = "grep -q '\"UP\"' <&3", 'read -r status <&3 && [[ $status == *" 200 "* ]]'
    for label, check in (("viejo", old), ("nuevo", new)):
        code = subprocess.run(["docker", "exec", f"{prefix}-keycloak-1", "bash", "-c", ask_ready + check]).returncode
        events.append(f"BD caída, health check {label}: exit {code}")
    shown = subprocess.run(
        ["docker", "exec", f"{prefix}-keycloak-1", "bash", "-c", ask_ready + "cat <&3"], capture_output=True, text=True
    )
    (out / "health-ready-bd-caida.txt").write_text(shown.stdout, encoding="utf-8")


threads: list[threading.Thread] = []
events: list[str] = []
loop = threading.Thread(target=client)
loop.start()
try:
    time.sleep(10)
    phase["name"] = "bd"
    time.sleep(1)  # a request in flight when the fault starts belongs to this phase
    docker("stop", "postgres")
    stopped = time.monotonic()
    time.sleep(45)
    health_checks()
    time.sleep(max(0, stopped + 60 - time.monotonic()))
    docker("start", "postgres")
    time.sleep(AFTER)
    phase["name"] = "entre"
    time.sleep(10)
    phase["name"] = "replica"
    time.sleep(1)  # a request in flight when the fault starts belongs to this phase
    docker("kill", "keycloak-2")
    time.sleep(15)
    docker("start", "keycloak-2")
    time.sleep(AFTER)
finally:
    running = False
    loop.join()
    for thread in threads:
        thread.join()

samples.sort()
(out / "peticiones.csv").write_text(
    "epoch,fase,peticion,resultado,duracion_s\n" + "".join(f"{t:.3f},{k},{r},{d:.3f}\n" for t, k, r, d in samples),
    encoding="utf-8",
)
lines = events[:]
for name in ("antes", "bd", "entre", "replica"):
    failed = 0
    for kind in REQUESTS:
        results = Counter(r for _, k, r, _ in samples if k == f"{name},{kind}")
        failed += sum(results.values()) - results["200"]
        lines.append(f"{name} {kind}: {dict(results)}")
    lines.append(f"{name}: {failed} fallos de {sum(1 for s in samples if s[1].startswith(name + ','))} peticiones")
healthy = all(r == "200" for _, k, r, _ in samples if k.split(",")[0] in ("antes", "entre"))
lines.append("medido" if healthy else "INCONCLUSO: hay fallos antes de la primera falla o entre las dos")
(out / "resumen.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
print("\n".join(lines))
sys.exit(0 if healthy else 3)
