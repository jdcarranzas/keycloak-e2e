# keycloak-e2e

An identity platform built on Keycloak, end to end: **one image** is built, verified at four levels (component, integration,
system and quality attributes), deployed with Terraform, and operated with SLOs and a GameDay.

```mermaid
flowchart LR
  V[versions.env<br/>version + digest] --> I[platform/image<br/>optimized Keycloak image]
  I --> C[verification/component<br/>SQL · JUnit · vitest · mutation]
  I --> N[verification/integration<br/>Testcontainers · contracts]
  I --> S[verification/system<br/>black-box API and UI]
  I --> Q[verification/quality<br/>QS-1 … QS-6]
  I --> T[platform/terraform<br/>HAProxy · 2 replicas · PostgreSQL]
  T --> O[platform/observability<br/>Prometheus · Loki · Grafana · SLO alerts]
  O --> G[platform/gameday<br/>fault injection · runbooks]
```

## What it is

| Folder | Contents |
|---|---|
| `platform/` | Image, Terraform (network, database, Keycloak replicas, load balancer), OPA policies, observability stack, deployment scripts, runbooks, Pre-Mortem and GameDay logs |
| `verification/` | Test suites at four levels, with their requirements, design notes and evidence summaries |
| `versions.env` | The single source of versions and digests (ADR-0001); Keycloak `26.8.4` (ADR-0002) |
| `evidence/` | Time series and summary of the GameDay drills |
| `scripts/` | `fetch-keycloak.sh` (Keycloak sources on demand), version loaders and repository checks |
| `docs/` | Provenance of every imported file, user stories, ADRs |

## Why

The platform and its verification started as two separate course projects that tested **different builds** of Keycloak: the
platform deployed the official `26.8.0` image, while the test suites ran against a `999.0.0-SNAPSHOT` compiled from source.
This repository joins them so that what is tested is what is deployed, with one source of versions and one CI.

## How to run

Requirements: Docker, Terraform, `just`, Git Bash or Linux, PowerShell 7 for the operation scripts.

```bash
# Platform, quick local stack (from platform/); every version comes from versions.env
cp .env.example .env            # then set the passwords
docker compose --env-file ../versions.env --env-file .env up -d --build

# Verification suites load versions.env themselves; for a manual docker compose, first:
. scripts/versions.sh

# Verification suites that compile or patch Keycloak need its sources first
scripts/fetch-keycloak.sh d22c7c587818ecf3517c349e9efa199b24623bbe .
```

Deployment with Terraform and day-2 operation: `platform/deploy/DESPLIEGUE.md` and `platform/deploy/OPERACION.md`
(Spanish).

## How it's tested

| Level | Where | What |
|---|---|---|
| Infrastructure | `platform/terraform/policy/` | 12 OPA policies with 12 unit tests (`conftest verify`) |
| Alerts | `platform/observability/prometheus/tests/` | 10 SLO alerts with `promtool test rules` |
| Component (D1) | `verification/component/` | SQL, JUnit and vitest tests on the Organizations feature, mutation testing |
| Integration (D2) | `verification/integration/` | Keycloak with PostgreSQL, SMTP and an external IdP; consumer-driven contract for the admin API |
| System (D3) | `verification/system/` | Black-box API and UI scenarios, fault experiments, exploratory session |
| Quality (D4) | `verification/quality/` | Performance, scalability, security, deployability, integrability and modifiability scenarios |

### Results on Keycloak 26.8.4

| Suite | What was tested | Pass | Expected failures | Evidence |
|---|---|---|---|---|
| System (KC-08) | Published image, two replicas behind HAProxy | 54 | 3 | [KC-08](verification/system/evidence/KC-08-imagen-publicada.md) |
| Integration (KC-09) | Published image, with Testcontainers | 42 | 12 | [KC-09](verification/integration/evidence/KC-09-imagen-publicada.md) |
| Component (KC-10) | Source code of tag 26.8.4, not the published image | 115 | 0 | [KC-10](verification/component/evidence/KC-10-fuentes-26.8.4.md) |

An expected failure is a known defect or an accepted version difference: the suite fails if it starts to pass. The figures of the course deliveries, also in `verification/`, come from the
`999.0.0-SNAPSHOT` build (`d22c7c58`) and are historical.

Quality scenarios (KC-12), published image on the Terraform deployment (two replicas behind HAProxy); QS-1 and QS-2 are medians of three
runs, and QS-5 is one run:

| Scenario | Result | Verdict |
|---|---|---|
| QS-1, 20 users | p95 41 ms, no server errors | PASS |
| QS-2, 200 users | p95 30 ms, no server errors | PASS |
| QS-2b, 400 users | p95 742 ms (threshold 250 ms), no server errors | **FAIL** |
| QS-3, password guessing, default realm settings | The attacker gets in, 3 of 3 runs | **FAIL** |
| QS-3, with temporary lockout | The attacker never gets in, 3 of 3 runs | PASS |
| QS-4, rolling deployment, one login every 500 ms | 0 failed logins in each of 3 runs, before and after the fixes of KC-13a | PASS |
| QS-5, new application, as Keycloak's guide says | The token of an existing client changes | **FAIL** |
| QS-5, new application, with its own mapper | Existing clients do not change | PASS |

These figures compare configurations on one machine; they do not promise capacity. QS-6 does not depend
on the topology and was measured on the course's compose setup. Details, hypotheses and limits: [KC-12](verification/quality/evidence/KC-12-plataforma.md)
and [KC-13a](verification/quality/evidence/KC-13a-despliegue.md) (Spanish).

GameDay (KC-16), isolated copy of the platform, **one run per scenario**; `just gameday database | replica | saturation`:

| Fault | Detected in | Recovered in | Logins during the fault |
|---|---|---|---|
| Database down, 300 s | 92 s | 7 s | 297 of 301 failed |
| One replica killed, 180 s | 94 s | 7 s (both replicas back) | 0 of 180 failed |
| Saturation, 360 s | 190 s | 2 s | 341 of 361 failed |

Detection is the first expected alert; recovery starts at the mitigation. This Prometheus had minutes of history, so burn rate alerts fired sooner
than they would in a real deployment. Series and limits: [`evidence/gameday/`](evidence/gameday/README.md) (Spanish).

There are **14 known open defects**: 10 in Keycloak and 4 elsewhere (Keycloak's documentation, a test setup and a
custom build). All are in [`docs/DEFECTOS.md`](docs/DEFECTOS.md) (Spanish).

## Project status

Batch 01 is done: one repo, one version, one CI that publishes the image. Batch 02 is done, except for one open box of KC-11: the system and integration
suites run against that image, the component suite runs on its source release, and the known defects are in one registry. The
quality scenarios are measured on the Terraform deployment, and the load balancer's health check policy is decided with those figures
([ADR-0004](docs/adr/0004-liveness-en-el-balanceador.md)). Batch 03 is done: the GameDay
runs with one command per scenario, and the project page is in [`docs/portfolio/keycloak.md`](docs/portfolio/keycloak.md).

**My role.** Both projects were team course projects. I wrote most of the work: all of the platform and 311 of the 355
verification files, by first version of each file. The performance, scalability and security scenarios (QS-1 to QS-3) were done
by teammates. Their names are not published here.

**License.** There is no license file yet: the work was written in a team, and I cannot license my teammates' code without their
agreement. Material derived from Keycloak keeps its Apache-2.0 terms (see `NOTICE`).
