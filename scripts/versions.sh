# shellcheck shell=bash # sourced / run with `bash file`, no shebang
# Source me: exports every KEY=value of versions.env (the single source of versions, KC-04).
#   . "$(git rev-parse --show-toplevel)/scripts/versions.sh"
# Values already set in the environment win, so KC_IMAGE-style overrides keep working.
_versions_file="$(git rev-parse --show-toplevel)/versions.env"
while IFS='=' read -r _k _v; do
  [[ "$_k" =~ ^[A-Z][A-Z0-9_]*$ ]] || continue
  [[ -n "${!_k:-}" ]] || export "$_k=${_v%$'\r'}"
done < "$_versions_file"
unset _versions_file _k _v
