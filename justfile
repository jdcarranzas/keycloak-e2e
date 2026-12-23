# One command for what CI checks (STANDARD.md §3, stages 1-6). Every tool runs in a container pinned in versions.env or in
# tools/*.Dockerfile, so Windows (Git Bash) and Linux run the same thing. Needs: bash, git, docker, just.

set shell := ["bash", "-euo", "pipefail", "-c"]
set windows-shell := ["bash", "-euo", "pipefail", "-c"]
set dotenv-load := false

tool := "bash scripts/tool.sh"
env := ". scripts/versions.sh"
py := "keycloak-e2e/tools-python:local"
node := "keycloak-e2e/tools-node:local"
pwsh := "keycloak-e2e/tools-pwsh:local"
java := "keycloak-e2e/tools-java:local"

# Java formatted with google-java-format (AOSP, 4 spaces like Keycloak). component/tests/java is excluded: it is a byte-identical
# copy of the tests that keycloak-tests.patch adds to Keycloak, and it follows Keycloak's own style.
java_files := "git ls-files 'verification/integration/it/*.java'"

default:
    @just --list

# Stages 1-6, the same as CI.
check: hygiene format lint types test regression

# Build the tool images (cached after the first time).
tools:
    docker build -q -f tools/python.Dockerfile -t {{py}} . >/dev/null
    docker build -q -f tools/node.Dockerfile -t {{node}} . >/dev/null
    docker build -q -f tools/pwsh.Dockerfile -t {{pwsh}} . >/dev/null
    docker build -q -f tools/java.Dockerfile -t {{java}} . >/dev/null

# 1. Secrets in the whole history, files over 5 MB, README sections, .gitignore.
hygiene: tools
    {{env}}; {{tool}} "$GITLEAKS_IMAGE" git --redact --no-banner --exit-code 1 /repo
    {{tool}} {{py}} python scripts/hygiene.py $(git ls-files)

# 2. Formatting without changes (`just fmt` applies it).
format: tools
    {{env}}; {{tool}} -w platform/terraform --entrypoint terraform "$TERRAFORM_IMAGE" fmt -check -recursive -diff
    {{tool}} {{py}} ruff format --check --diff --no-cache .
    {{tool}} {{node}} prettier --check '**/*.{js,mjs,cjs,ts}'
    {{tool}} --entrypoint java {{java}} -jar /opt/google-java-format.jar --aosp --skip-reflowing-long-strings --dry-run --set-exit-if-changed $({{java_files}})

# Apply every formatter.
fmt: tools
    {{env}}; {{tool}} -w platform/terraform --entrypoint terraform "$TERRAFORM_IMAGE" fmt -recursive
    {{tool}} {{py}} ruff format --no-cache .
    {{tool}} {{node}} prettier --write --log-level warn '**/*.{js,mjs,cjs,ts}'
    {{tool}} --entrypoint java {{java}} -jar /opt/google-java-format.jar --aosp --skip-reflowing-long-strings --replace $({{java_files}})

# 3. Linters, plus the repository's own checks (paths of the old layout, versions written by hand).
lint: tools
    bash scripts/check-paths.sh
    bash scripts/check-versions.sh
    {{tool}} {{py}} python scripts/check_defects.py
    {{env}}; for f in $(git ls-files '*Dockerfile*'); do {{tool}} "$HADOLINT_IMAGE" hadolint --no-color "$f"; done
    {{tool}} {{py}} yamllint -s $(git ls-files '*.yml' '*.yaml')
    {{env}}; {{tool}} -w platform/terraform --entrypoint sh "$TFLINT_IMAGE" -c 'tflint --init >/dev/null && tflint --recursive --format compact'
    {{env}}; {{tool}} -w platform/terraform "$CHECKOV_IMAGE" --config-file .checkov.yaml --skip-download --compact --quiet
    {{env}}; {{tool}} "$SHELLCHECK_IMAGE" $(git ls-files '*.sh')
    {{tool}} {{pwsh}} pwsh -NoProfile -File scripts/pssa.ps1 $(git ls-files '*.ps1' '*.psm1')
    {{tool}} {{py}} ruff check --no-cache .

# 4. Types: terraform validate, compilation of the Java tests, pyright (basic).
types: tools
    {{env}}; {{tool}} -w platform/terraform -e TF_DATA_DIR=/tmp/tf --entrypoint sh "$TERRAFORM_IMAGE" -c 'terraform init -backend=false -lockfile=readonly -input=false >/dev/null && terraform validate'
    {{tool}} -r -v keycloak-e2e-m2:/m2 {{java}} sh -c 'cp -r verification/integration/it /tmp/it && cd /tmp/it && mvn -B -q -Dmaven.repo.local=/m2 test-compile'
    {{tool}} {{py}} pyright

# 5. Tests: OPA policy units, alert rule units (every alert fires in some case), D2 consumer contract. One JUnit in reports/.
test: tools
    mkdir -p reports && rm -f reports/junit*.xml
    {{env}}; {{tool}} -w platform/terraform/policy "$CONFTEST_IMAGE" verify --policy . --output junit > reports/junit-conftest.xml
    {{env}}; {{tool}} -w platform/observability/prometheus --entrypoint promtool "$PROMETHEUS_IMAGE" test rules --junit=/repo/reports/junit-promtool.xml tests/slo-alertas.test.yml
    {{tool}} {{py}} python platform/tests/alert_coverage.py platform/observability/prometheus/rules/slo-alertas.yml platform/observability/prometheus/tests/slo-alertas.test.yml reports/junit-alerts.xml
    bash scripts/contract-consumer.sh || true   # its known FAIL (D2-H8) is judged by junit.py below; a crash leaves no report
    {{tool}} {{py}} python scripts/junit.py --suite contract reports/junit.xml reports/junit-conftest.xml reports/junit-promtool.xml reports/junit-alerts.xml reports/junit-contract.xml

# 6. Regression: terraform plan dev/prod against OPA, observability configs, negative checks; writes metrics.extra.json.
regression: tools
    bash platform/tests/regression.sh

# System suite (KC-08) on a throwaway deployment of the published image; not part of `check`. `just verify-system compose`: D3's own compose.
verify-system *args:
    bash verification/system/scripts/verify-system.sh {{args}}

# Integration suites (KC-09) with Testcontainers and the published image; not part of `check`. Arguments: suites (default: all).
verify-integration *args:
    bash verification/integration/scripts/verify-integration.sh {{args}}

# Component suites (KC-10) on the sources of the deployed release: SQL, JUnit, mutation, vitest; not part of `check`. Arguments: tiers (default: all).
verify-component *args:
    bash verification/component/scripts/verify-component.sh {{args}}

# One GameDay scenario (KC-16) on a throwaway deployment, about 13 min; not part of `check`. `just gameday database | replica | saturation`
gameday scenario:
    python platform/gameday/drill.py {{scenario}}
