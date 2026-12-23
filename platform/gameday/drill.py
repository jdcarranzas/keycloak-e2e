"""KC-16: one GameDay scenario, start to end, on a throwaway copy of the platform (keycloak-verify-prod-*).

    just gameday database | replica | saturation          (python platform/gameday/drill.py <scenario>)
    python platform/gameday/drill.py --self-test

Steady state -> fault -> mitigation -> observation -> verdict. It has its own Prometheus (127.0.0.1:19090), with the scrape
configuration and the alert rules of the platform but without Alertmanager: nothing is notified. The hypotheses, the times and
the verdicts were fixed in docs/historias/tanda-03.md (R10) before the first run.
Output: evidence/gameday/<scenario>.json. Logs: platform/gameday/runs/ (not versioned).
Exit: 0 PASS · 1 FAIL · 2 leftovers or other containers changed · 3 INCONCLUSIVE.
"""

import csv
import io
import json
import math
import os
import re
import shutil
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import UTC, datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OWN = "keycloak-verify-"
PREFIX = OWN + "prod"
PROMETHEUS, KEYCLOAK, STATS = "http://127.0.0.1:19090", "http://127.0.0.1:18081", "http://127.0.0.1:18405/stats;csv"
HELPERS = [f"{PREFIX}-{name}" for name in ("k6-peak", "k6-nominal", "prometheus", "postgres-exporter")]
STEADY, AFTER, STEP = 180, 240, 15
GOOD_MS, GOOD_IN_A_ROW = 250, 10  # recovered: ten logins in a row, one per second, with 200 in 250 ms (the latency SLO)
CPUS_FAULT, CPUS_NORMAL, PEAK = "0.15", "2", "60"  # those of gameday.ps1 and prod.tfvars
SCENARIOS = {
    "database": {"fault_s": 300, "expected": ["PostgreSQLCaido", "KeycloakDisponibilidadBurnRateAlto"]},
    "replica": {"fault_s": 180, "expected": ["KeycloakReplicaCaida"]},
    "saturation": {"fault_s": 360, "expected": ["KeycloakLatenciaBurnRateAlto", "BalanceadorBurnRateAlto"]},
}
FRONT = 'haproxy_frontend_http_responses_total{proxy="fe_keycloak"'
REALMS = 'job="keycloak", uri=~"/realms/.+"'
SERIES = {
    "traffic_rps": f"sum(rate({FRONT}}}[1m]))",
    "errors_5xx_ratio": f'(sum(rate({FRONT}, code="5xx"}}[1m])) or vector(0)) / sum(rate({FRONT}}}[1m]))',
    "p95_ms": f"1000 * histogram_quantile(0.95, sum by (le) (rate(http_server_requests_seconds_bucket{{{REALMS}}}[1m])))",
    "replicas_up": 'max(haproxy_backend_active_servers{proxy="be_keycloak"})',
    "burn_rate_availability_5m": "keycloak:sli_disponibilidad:error_ratio_rate5m / 0.005",
    "burn_rate_latency_5m": "keycloak:sli_latencia:error_ratio_rate5m / 0.05",
    "burn_rate_load_balancer_5m": f'(sum(rate({FRONT}, code="5xx"}}[5m])) or vector(0)) / sum(rate({FRONT}}}[5m])) / 0.005',
}


class InconclusiveError(Exception):
    pass


def docker(*args: str, env: dict[str, str] | None = None) -> str:
    done = subprocess.run(
        ["docker", *args], capture_output=True, text=True, encoding="utf-8", env={**os.environ, **(env or {})}
    )
    if done.returncode:
        raise InconclusiveError(f"docker {args[0]}: {done.stderr.strip()}")
    return done.stdout.strip()


def owned(name: str) -> str:
    if not name.startswith(OWN):
        raise SystemExit(f"STOP: {name} is not {OWN}*: no fault is injected")
    return name


def get(url: str, form: dict[str, str] | None = None, timeout: float = 5) -> tuple[int, str]:
    data = urllib.parse.urlencode(form).encode() if form else None
    try:
        with urllib.request.urlopen(url, data, timeout=timeout) as response:
            return response.status, response.read().decode()
    except urllib.error.HTTPError as error:
        return error.code, ""
    except OSError:
        return 0, ""


def query(path: str, **params: str) -> list:
    status, body = get(f"{PROMETHEUS}/api/v1/{path}?{urllib.parse.urlencode(params)}")
    if status != 200:
        return []
    data = json.loads(body)["data"]
    return data.get("result", data.get("alerts", []))


def recovered_after(samples: list[tuple[float, bool]], start: float) -> float | None:
    """Seconds from `start` to the first of GOOD_IN_A_ROW good samples in a row; None if it never happens."""
    row: list[float] = []
    for at, good in samples:
        if at < start:
            continue
        row = [*row, at] if good else []
        if len(row) == GOOD_IN_A_ROW:
            return round(row[0] - start, 1)
    return None


class Watch(threading.Thread):
    """Every second: a user login and the active servers of HAProxy. Every two: the alerts of Prometheus."""

    def __init__(self) -> None:
        super().__init__(daemon=True)
        self.logins: list[tuple[float, int, float]] = []
        self.servers: list[tuple[float, int]] = []
        self.alerts: dict[str, dict[str, float]] = {}
        self.stop = threading.Event()
        self.pending: list[threading.Thread] = []

    def login(self, n: int) -> None:
        form = {
            "client_id": "sq-login",
            "grant_type": "password",
            "username": f"miembro-{n % 1000 + 1:05}",
            "password": "Secreta-123",
        }
        start = time.time()
        status, _ = get(f"{KEYCLOAK}/realms/team-f/protocol/openid-connect/token", form, timeout=10)
        self.logins.append((start, status, (time.time() - start) * 1000))

    def poll(self, n: int) -> None:
        now = time.time()
        rows = csv.DictReader(io.StringIO(get(STATS, timeout=3)[1].removeprefix("# ")))
        up = [
            r
            for r in rows
            if r["pxname"] == "be_keycloak" and r["svname"].startswith("keycloak-") and r["status"] == "UP"
        ]
        self.servers.append((now, len(up)))
        if n % 2:
            return
        firing = set()
        for alert in query("alerts"):
            if alert["state"] == "firing":
                firing.add(alert["labels"]["alertname"])
                self.alerts.setdefault(alert["labels"]["alertname"], {"firing": now})
        for name, seen in self.alerts.items():
            if name in firing:
                seen.pop("resolved", None)
            else:
                seen.setdefault("resolved", now)

    def run(self) -> None:
        n, due = 0, time.monotonic()
        while not self.stop.is_set():
            for work in (self.login, self.poll):
                self.pending.append(threading.Thread(target=work, args=(n,), daemon=True))
                self.pending[-1].start()
            n, due = n + 1, due + 1
            time.sleep(max(0, due - time.monotonic()))

    def finish(self) -> None:
        self.stop.set()
        self.join()
        for thread in self.pending:
            thread.join()
        self.logins.sort()
        self.servers.sort()


def bash(*args: str, out: Path, env: dict[str, str] | None = None) -> int:
    with open(out, "a", encoding="utf-8") as log:
        shell = shutil.which("bash") or "bash"  # on Windows, plain "bash" may be that of WSL
        return subprocess.run(
            [shell, *args], cwd=ROOT, stdout=log, stderr=log, env={**os.environ, **(env or {})}
        ).returncode


def start_helpers(run: Path) -> None:
    text = (ROOT / ".verify/terraform/run.env").read_text(encoding="utf-8")
    secrets = dict(re.findall(r'^declare -\S+ (\w+)="(.*)"$', text, re.M))
    versions = dict(re.findall(r"^(\w+)=(\S+)$", (ROOT / "versions.env").read_text(encoding="utf-8"), re.M))
    observability = ROOT / "platform/observability"
    config = (observability / "prometheus/prometheus.yml").read_text(encoding="utf-8")
    config = re.sub(r"(?ms)^alerting:.*?(?=^scrape_configs:)", "", config)  # same scrapes and rules, nobody to notify
    if "alertmanagers" in config:
        raise InconclusiveError("the Prometheus of the drill still has an Alertmanager")
    (run / "prometheus.yml").write_text(config, encoding="utf-8")
    network = f"{PREFIX}-backend"
    docker(
        "run", "-d", "--rm", "--name", f"{PREFIX}-postgres-exporter", "--network", network, "--network-alias", "postgres-exporter",
        "-e", "DATA_SOURCE_URI=postgres:5432/keycloak?sslmode=disable", "-e", "DATA_SOURCE_USER=keycloak", "-e", "DATA_SOURCE_PASS",
        versions["POSTGRES_EXPORTER_IMAGE"], env={"DATA_SOURCE_PASS": secrets["TF_VAR_db_password"]},
    )  # fmt: skip
    # The backend network is internal and cannot publish ports: Prometheus starts in the frontend one and joins both.
    docker(
        "run", "-d", "--rm", "--name", f"{PREFIX}-prometheus", "--network", f"{PREFIX}-frontend", "-p", "127.0.0.1:19090:9090",
        "-v", f"{(run / 'prometheus.yml').as_posix()}:/etc/prometheus/prometheus.yml:ro",
        "-v", f"{(observability / 'prometheus/rules').as_posix()}:/etc/prometheus/rules:ro", versions["PROMETHEUS_IMAGE"],
    )  # fmt: skip
    docker("network", "connect", network, f"{PREFIX}-prometheus")
    k6(versions["K6_IMAGE"], "nominal", "40m", secrets["ADMIN_PASSWORD"])


def k6(image: str, profile: str, duration: str, password: str) -> None:
    docker(
        "run", "-d", "--rm", "--name", f"{PREFIX}-k6-{'peak' if profile == 'pico' else 'nominal'}", "--network", f"{PREFIX}-backend",
        "-e", "KC_URL=http://keycloak-lb:8080", "-e", "KC_BOOTSTRAP_ADMIN_PASSWORD", "-e", f"PERFIL={profile}", "-e", f"DURACION={duration}",
        "-e", f"TASA_MAX={PEAK}", "-v", f"{(ROOT / 'platform/observability/k6').as_posix()}:/scripts:ro",
        image, "run", "--quiet", "/scripts/carga.js", env={"KC_BOOTSTRAP_ADMIN_PASSWORD": password},
    )  # fmt: skip


def inject(scenario: str) -> str:
    if scenario == "database":
        docker("stop", owned(f"{PREFIX}-postgres"))
        return "PostgreSQL stopped"
    if scenario == "replica":
        docker("kill", owned(f"{PREFIX}-keycloak-2"))
        return "replica keycloak-2 killed"
    for n in (1, 2):
        docker("update", "--cpus", CPUS_FAULT, owned(f"{PREFIX}-keycloak-{n}"))
    text = (ROOT / ".verify/terraform/run.env").read_text(encoding="utf-8")
    versions = (ROOT / "versions.env").read_text(encoding="utf-8")
    password = re.search(r'ADMIN_PASSWORD="(.*)"', text)
    image = re.search(r"^K6_IMAGE=(\S+)$", versions, re.M)
    assert password and image
    k6(image[1], "pico", "6m", password[1])
    return f"both replicas limited to {CPUS_FAULT} CPU, load rising to {PEAK} requests/s"


def mitigate(scenario: str) -> str:
    if scenario == "database":
        docker("start", owned(f"{PREFIX}-postgres"))
        return "PostgreSQL started"
    if scenario == "replica":
        docker("start", owned(f"{PREFIX}-keycloak-2"))
        return "replica keycloak-2 started"
    subprocess.run(["docker", "stop", "-t", "2", owned(f"{PREFIX}-k6-peak")], capture_output=True)
    for n in (1, 2):
        docker("update", "--cpus", CPUS_NORMAL, owned(f"{PREFIX}-keycloak-{n}"))
    return f"extra load stopped, both replicas back to {CPUS_NORMAL} CPU"


def export(start: float, end: float, zero: float) -> dict[str, list]:
    series = {}
    for name, expression in SERIES.items():
        result = query("query_range", query=expression, start=str(start), end=str(end), step=str(STEP))
        points = result[0]["values"] if result else []
        if not points:
            raise InconclusiveError(f"Prometheus has no data for {name}")
        series[name] = [
            [round(float(t) - zero), None if math.isnan(float(v)) else round(float(v), 4)] for t, v in points
        ]
    return series


def summary(scenario: str, watch: Watch, fault: float, fixed: float) -> dict:
    expected = SCENARIOS[scenario]["expected"]
    detected = {
        name: round(seen["firing"] - fault, 1)
        for name, seen in watch.alerts.items()
        if fault <= seen["firing"] <= fixed
    }
    during = [(status, ms) for at, status, ms in watch.logins if fault <= at < fixed]
    good = [(at, status == 200 and ms <= GOOD_MS) for at, status, ms in watch.logins]
    if scenario == "replica":  # users do not notice it: what comes back is the redundancy
        good = [(at, up == 2) for at, up in watch.servers]
    recovery = recovered_after(good, fixed)
    failed = sum(status != 200 for status, _ in during)
    ok = any(name in detected for name in expected) and recovery is not None and (scenario != "replica" or failed == 0)
    return {
        "verdict": "PASS" if ok else "FAIL",
        "detection_s": min((detected[n] for n in expected if n in detected), default=None),
        "recovery_s": recovery,
        "recovery_means": "both replicas UP in the load balancer"
        if scenario == "replica"
        else f"ten logins in a row with 200 in {GOOD_MS} ms",
        "alerts_fired_s": dict(sorted(detected.items(), key=lambda item: item[1])),
        "expected_alerts_that_did_not_fire": [name for name in expected if name not in detected],
        "alerts_after_mitigation_s": {
            n: round(s["firing"] - fault, 1) for n, s in watch.alerts.items() if s["firing"] > fixed
        },
        "alerts_resolved_s": {n: round(s["resolved"] - fault, 1) for n, s in watch.alerts.items() if "resolved" in s},
        "logins_during_fault": {
            "total": len(during),
            "failed": failed,
            "slower_than_250_ms": sum(ms > GOOD_MS for _, ms in during),
        },
    }


def drill(scenario: str, run: Path) -> dict:
    gate = subprocess.run([sys.executable, "verification/quality/scripts/carga.py", str(run / "load.txt")], cwd=ROOT)
    if gate.returncode:
        raise InconclusiveError("something else is using the machine")
    env = {
        "VERIFY_OUT": (run / "deployment").relative_to(ROOT).as_posix(),
        "REALM_JSON": "verification/quality/deploy/realm/team-f-realm.json",
    }
    if bash("verification/system/scripts/verify-system.sh", "up", out=run / "deploy.log", env=env):
        raise InconclusiveError("the platform did not get ready: " + (run / "deploy.log").as_posix())
    start_helpers(run)
    deadline = time.time() + 120
    while not (query("query", query=SERIES["traffic_rps"]) and query("query", query="pg_up == 1")):
        if time.time() > deadline:
            raise InconclusiveError("Prometheus sees neither traffic nor PostgreSQL")
        time.sleep(3)
    watch = Watch()
    begin = time.time()
    watch.start()
    print(f"{datetime.now():%T} steady state, {STEADY} s", flush=True)
    time.sleep(STEADY)
    if watch.alerts or any(status != 200 for _, status, _ in watch.logins):
        raise InconclusiveError(f"no steady state: alerts {list(watch.alerts)}, or failed logins")
    fault = time.time()
    injected = inject(scenario)
    print(f"{datetime.now():%T} FAULT: {injected}, {SCENARIOS[scenario]['fault_s']} s", flush=True)
    time.sleep(max(0, fault + SCENARIOS[scenario]["fault_s"] - time.time()))
    fixed = time.time()
    mitigated = mitigate(scenario)
    print(f"{datetime.now():%T} MITIGATION: {mitigated}, {AFTER} s", flush=True)
    time.sleep(max(0, fixed + AFTER - time.time()))
    end = time.time()
    watch.finish()
    (run / "logins.csv").write_text(
        "".join(f"{a - fault:.2f},{s},{ms:.0f}\n" for a, s, ms in watch.logins), encoding="utf-8"
    )
    image = re.search(
        r"^image_digest=\S+@(\S+)", (run / "deployment/environment.txt").read_text(encoding="utf-8"), re.M
    )
    return {
        "scenario": scenario,
        "date": datetime.fromtimestamp(fault, UTC).isoformat(timespec="seconds"),
        "conditions": {
            "keycloak": "26.8.4",
            "image_digest": image[1] if image else None,
            "topology": "2 Keycloak replicas (2 vCPU, 2 GB each) behind HAProxy, 1 PostgreSQL; isolated copy of platform/",
            "load": "5 requests/s (k6) plus one login per second",
            "machine": "one workstation, 32 CPUs, Docker Desktop on Windows 11",
            "runs": 1,
            "note": "One run. Prometheus had minutes of history, not 30 days: the 1 h and 6 h burn rate windows react sooner than in a "
            "deployment with history. The figures describe this machine and do not promise capacity or response times.",
        },
        "summary": summary(scenario, watch, fault, fixed),
        "events": [
            {"t": 0, "event": "fault", "detail": injected},
            {"t": round(fixed - fault), "event": "mitigation", "detail": mitigated},
        ],
        "series_unit": f"[seconds since the fault, value], every {STEP} s",
        "series": export(begin, end, fault),
    }


def main(scenario: str) -> int:
    run = ROOT / "platform/gameday/runs" / f"{datetime.now():%Y%m%d-%H%M%S}-{scenario}"
    run.mkdir(parents=True)
    code = 3
    try:
        result = drill(scenario, run)
        target = ROOT / "evidence/gameday" / f"{scenario}.json"
        target.parent.mkdir(parents=True, exist_ok=True)
        # One line per series: readable, and a small diff.
        lines = json.dumps({**result, "series": {}}, indent=2, ensure_ascii=False).removesuffix("{}\n}")
        rows = ",\n".join(f"    {json.dumps(name)}: {json.dumps(points)}" for name, points in result["series"].items())
        target.write_text(f"{lines}{{\n{rows}\n  }}\n}}\n", encoding="utf-8", newline="\n")
        print(json.dumps(result["summary"], indent=2))
        code = 0 if result["summary"]["verdict"] == "PASS" else 1
    except InconclusiveError as error:
        print(f"INCONCLUSIVE: {error}")
    finally:
        for name in HELPERS:
            subprocess.run(["docker", "rm", "-f", "-v", owned(name)], capture_output=True)
        if (ROOT / ".verify/terraform/run.env").exists():
            down = bash("verification/system/scripts/verify-system.sh", "down", out=run / "destroy.log")
            code = down or code
        print(f"gameday: {scenario}, exit {code}, logs in {run.relative_to(ROOT).as_posix()}")
    return code


def self_test() -> None:
    for name in ("keycloak-prod-postgres", "keycloak-dev-keycloak", "obs-prometheus", "keycloak-verify"):
        try:
            owned(name)
        except SystemExit:
            continue
        raise AssertionError(f"a fault on {name} was accepted")
    assert owned("keycloak-verify-prod-postgres")
    ten = [(float(t), True) for t in range(20, 30)]
    assert recovered_after([(1.0, True), (11.0, False), *ten], 10) == 10.0
    assert recovered_after([*ten[:9], (29.0, False)], 10) is None
    assert all(helper.startswith(OWN) for helper in HELPERS)
    print("drill: self-test ok")


if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]:
        self_test()
    elif len(sys.argv) == 2 and sys.argv[1] in SCENARIOS:
        sys.exit(main(sys.argv[1]))
    else:
        sys.exit(__doc__)
