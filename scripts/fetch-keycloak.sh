#!/usr/bin/env bash
# Download Keycloak sources at one commit into an ignored folder and apply the team's test patch.
#
#   scripts/fetch-keycloak.sh <40-char commit> [path ...]
#
# - Destination: $KEYCLOAK_SRC, default <repo>/.keycloak/src (ignored by git). Prints it on success.
# - Paths: sparse checkout of the given folders plus services/ and js/, which the patch touches.
#   Pass "." for the whole tree: the Maven builds (D1 java-tests, D2 kc-dist) parse the full reactor.
# - Blobless, shallow fetch: only the files of the selected paths are downloaded.
# - The patch is committed locally, so the experiment scripts can compare against HEAD
#   ("production code identical to HEAD") exactly as they did with the vendored copy.
set -euo pipefail

commit="${1:-}"
[[ "$commit" =~ ^[0-9a-f]{40}$ ]] || { echo "usage: $0 <40-char commit> [path ...]" >&2; exit 2; }
shift

root="$(git rev-parse --show-toplevel)"
dest="${KEYCLOAK_SRC:-$root/.keycloak/src}"
patch="$root/verification/component/patches/keycloak-tests.patch"

full=false
paths=(services js)
for p in "$@"; do
  if [[ "$p" == "." ]]; then full=true; else paths+=("$p"); fi
done
want="$commit full=$full ${paths[*]}"

# keycloak-tests.patch was made on the commit of the deliveries. On any other one (KC-10):
# - its changes to pnpm-lock.yaml and package.json, which only add UI coverage, do not apply and are left out;
# - the tests written for that release come in their own patch.
exclude=()
extra="$root/verification/component/patches/keycloak-26.8.4-tests.patch"
if grep -q "^KEYCLOAK_COMMIT=$commit" "$root/versions.env"; then
  exclude=(--exclude=js/pnpm-lock.yaml --exclude=js/apps/admin-ui/package.json)
  want="$want $(git hash-object "$extra")"
else
  extra=""
fi

if [[ -f "$dest/.git/fetched" && "$(cat "$dest/.git/fetched")" == "$want" ]]; then
  echo "$dest"
  exit 0
fi

rm -rf "$dest"
mkdir -p "$dest"
g() { git -C "$dest" -c core.longpaths=true -c advice.detachedHead=false "$@"; }
g init -q
g config core.longpaths true
g config core.autocrlf false
g remote add origin https://github.com/keycloak/keycloak.git
if [[ "$full" == false ]]; then
  g sparse-checkout set "${paths[@]}"
fi
g fetch -q --depth 1 --filter=blob:none origin "$commit"
g checkout -q FETCH_HEAD
g apply --whitespace=nowarn "${exclude[@]}" "$patch"
[[ -z "$extra" ]] || g apply --whitespace=nowarn "$extra"
g add -A
g -c user.name=fetch-keycloak -c user.email=fetch-keycloak@localhost commit -q -m "keycloak-tests.patch"
echo "$want" > "$dest/.git/fetched"
echo "$dest"
