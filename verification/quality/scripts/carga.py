"""KC-12: load of the machine before a measurement, averaged over 30 s. Exit 3 if something foreign is using the CPU.

    python scripts/carga.py <output file>

Limits, set in R8 before measuring: one container over 1 CPU, all of them over 2 CPU, or the whole machine over 25 %.
Nothing of keycloak-verify-* may be running yet: one measurement at a time.
"""

import subprocess
import sys
import time
from pathlib import Path
from statistics import mean

SECONDS, ONE, ALL, MACHINE = 30, 100.0, 200.0, 25.0  # 100 % = 1 CPU, except MACHINE: share of the whole machine
CPU = "(Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter \"Name='_Total'\").PercentProcessorTime"


def run(*command: str) -> str:
    return subprocess.run(command, capture_output=True, text=True, check=True).stdout


samples: list[dict[str, float]] = []
machine: list[float] = []
end = time.monotonic() + SECONDS
while time.monotonic() < end:
    rows = (
        line.rsplit(" ", 1)
        for line in run("docker", "stats", "--no-stream", "--format", "{{.Name}} {{.CPUPerc}}").splitlines()
    )
    samples.append({name: float(cpu.rstrip("%")) for name, cpu in rows})
    if sys.platform == "win32":
        machine.append(float(run("pwsh", "-NoProfile", "-Command", CPU)))

average = {name: mean(s.get(name, 0.0) for s in samples) for name in sorted({n for s in samples for n in s})}
total, busiest = sum(average.values()), max(average.values(), default=0.0)
reasons = [f"{name} uses {cpu:.0f} %" for name, cpu in average.items() if cpu > ONE]
reasons += [f"all the containers use {total:.0f} %"] if total > ALL else []
reasons += [f"the machine is at {mean(machine):.0f} %"] if machine and mean(machine) > MACHINE else []
reasons += [f"{name} is still running" for name in average if name.startswith("keycloak-verify")]
lines = [f"{len(samples)} samples in {SECONDS} s; 100 % = 1 CPU"]
lines += [f"{name} {cpu:.1f} %" for name, cpu in average.items()]
lines += [
    f"containers: {total:.1f} %, busiest {busiest:.1f} %; machine: {mean(machine):.1f} % of all CPUs"
    if machine
    else f"containers: {total:.1f} %"
]
lines += ["load: STOP, " + "; ".join(reasons) if reasons else "load: ok"]
Path(sys.argv[1]).write_text("\n".join(lines) + "\n", encoding="utf-8")
print("\n".join(lines[-2:]))
sys.exit(3 if reasons else 0)
