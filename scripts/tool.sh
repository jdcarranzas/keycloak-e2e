#!/usr/bin/env bash
# Runs one pinned tool container with the repository mounted at /repo (KC-05). Works from Git Bash on Windows and on Linux.
# Usage: scripts/tool.sh [-w DIR] [-v VOLUME:PATH] IMAGE [ARGS...]
#   -w DIR          working directory, relative to the repository root
#   -v VOLUME:PATH  extra named volume (e.g. the Maven cache)
#   -r              keep the image's user (for steps that write only inside the container and its volumes)
set -euo pipefail
root=$(git rev-parse --show-toplevel)
host=$root
opts=()
as_user=1
[ "${1:-}" = -r ] && { as_user=0; shift; }
if command -v cygpath >/dev/null 2>&1; then
  host=$(cygpath -m "$root")   # Docker Desktop needs D:/... ; MSYS would rewrite /repo otherwise
  export MSYS_NO_PATHCONV=1
elif [ "$as_user" = 1 ]; then
  opts+=(--user "$(id -u):$(id -g)" -e HOME=/tmp)   # files written by formatters stay owned by the user
fi
workdir=/repo
while [ $# -gt 0 ]; do
  case "$1" in
    -w) workdir=/repo/$2; shift 2 ;;
    -v) opts+=(-v "$2"); shift 2 ;;
    *) break ;;
  esac
done
exec docker run --rm "${opts[@]}" -v "$host:/repo" -w "$workdir" "$@"
