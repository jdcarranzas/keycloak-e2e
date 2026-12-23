# Keycloak, end to end

One Keycloak image is built, tested at four levels, deployed with Terraform and broken on purpose. What is tested is what is deployed.

*Unless a line says "historical", figures are from December 2026, on Keycloak 26.8.4 and one workstation. They compare configurations; they do not
promise capacity.*

## What it is

An identity platform: HAProxy in front of two Keycloak replicas that share one PostgreSQL database. Terraform creates it, 12 policies check every
plan, and 10 service-level alerts watch it. The same repository holds the test suites, a registry of known defects and the fault drills.

The deployment graph in `metrics.extra.json` is generated from the Terraform plan, not drawn by hand.

## Why

It started as two course projects that tested **different builds** of Keycloak: the platform deployed the official 26.8.0 image, and the test suites
ran against a snapshot compiled from source. A green suite said little about what was deployed.

Now one file pins every version, and one pipeline builds, scans and publishes the image.

## The hard decision

**What should the load balancer ask a replica: "are you alive?" (liveness) or "can you reach the database?" (readiness)?**

Readiness looks safer. But both replicas share the database, so when it goes down, both leave the load balancer at once. An earlier drill had shown
the cost (historical, November 2026): users got 503 for everything, and because no request reached Keycloak, its error-rate alerts stayed silent.

I wrote the rule before measuring: first, no failed logins during a deployment; then, fewer failures with the database down; readiness if they tie.

| | Liveness | Readiness |
|---|---|---|
| Rolling deployment, failed logins in 3 runs | 0 · 0 · 0 | 0 · 0 · 0 |
| Database down for 60 s, failed requests, one run | **123 of 723** | 487 of 732 |
| Replica killed and restarted, failed requests, one run | 1 of 453 | **0 of 462** |

**The load balancer uses liveness.** With the database down, logins fail either way, but applications can still fetch the keys that validate the tokens
they already have. The container health check and the deployment script use readiness, because there the question is about one replica, not both.

- **What changed.** The old container check said "healthy" with the database down: it accepted any `UP` in the response. The new one requires a 200.
- **What did not.** I expected deployments to fail logins before the fix. They did not: 0 failed logins in 3 runs before, and 0 in 3 runs after.
- **What it costs.** One request got a 503 just after a replica restarted, and the load balancer does not notice a database outage. Other alerts do.

## How it is verified

| Level | What is tested | Passed | Expected failures |
|---|---|---|---|
| System | Published image, two replicas behind HAProxy | 54 | 3 |
| Integration | Published image with PostgreSQL, email and an external identity provider | 42 | 12 |
| Component | Source code of the same release | 115 | 0 |

An expected failure is a known defect or an accepted version difference. If one starts to pass, the suite fails and someone has to look.

The quality scenarios include the ones that fail: with 200 users, p95 is 30 ms; with 400 it is 742 ms, over the 250 ms threshold. With the default
realm settings, a password-guessing attacker gets in; with temporary lockout, they do not. The registry has 14 open defects, 10 of them in Keycloak.

## What happens when it breaks

One command injects each fault into a throwaway copy, records it and cleans up. One run each, on 22 December 2026:

| Fault | Detected in | Recovered in | Logins during the fault |
|---|---|---|---|
| Database down, 300 s | 92 s | 7 s | 297 of 301 failed |
| One replica killed, 180 s | 94 s | 7 s | 0 of 180 failed |
| Saturation, 360 s | 190 s | 2 s | 341 of 361 failed |

**The saturation was forced.** The script limited each replica to 0.15 CPU, from its usual 2, and raised the load from 5 to 60 requests per second.
It is not the platform's normal capacity.

Detection is the first expected alert. Recovery starts when the script removes the fault, so it leaves out the time a person needs to diagnose it. The
copy had minutes of metrics history instead of 30 days, so alerts based on the error budget, like the one for saturation, fired sooner than they would
in production.

Saturation taught the most: about 54 % of responses were errors, and Keycloak's own availability metric showed none, because those requests never
reached it. The alert measured at the load balancer saw them; a latency alert fired two seconds later.

The time series, with their date and conditions, are in `evidence/gameday/`.

## My role and what is still open

Both course projects were done in teams. I wrote all of the platform and 311 of the 355 verification files, counted by who wrote the first version of
each file. Teammates did the performance, scalability and password-guessing scenarios. I later joined both projects in this repository, moved
the suites to the released image and repeated the measurements.

**Historical figures.** The course deliveries measured a source snapshot, not the image deployed here. Their results stay in the repository, marked as
historical, and are not mixed with the ones above.

**Still open.** Each drill ran once, on one machine. Burn-rate alerts have not been tested with a full 30 days of history. There is no TLS and no cloud
deployment.
