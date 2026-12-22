# shellcheck shell=bash
# Source me: environment of the component suite (KC-10), shared by verify-component.sh and the experiment scripts.
# Own compose project, free port and own sources: the original names (team-f-delivery1) belong to the course delivery.
_root=$(git rev-parse --show-toplevel)
# shellcheck disable=SC1091 # versions.sh only exports the KEY=value lines of versions.env
. "$_root/scripts/versions.sh"
export COMPOSE_PROJECT_NAME=keycloak-verify-d1 KC_DB_PORT=${KC_DB_PORT:-0} UI_TESTS_IMAGE=keycloak-e2e/ui-tests:local
# Not .keycloak/src: `just test` keeps there the sources of the deliveries.
export KEYCLOAK_SRC=${KEYCLOAK_SRC:-$_root/.keycloak/component}
export MSYS_NO_PATHCONV=1
unset _root
