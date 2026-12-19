#!/bin/sh
# Fails when the branch, compared with its base, still adds or modifies files under docs/1-WIP/.
# A draft PR may keep its PRD, changeset and initial-discovery companion there; a ready PR may not.
#
# Usage: scripts/check-unwrapped-wip.sh [--base <ref>]   (default base: origin/main)
set -eu

base="origin/main"
while [ $# -gt 0 ]; do
  case "$1" in
    --base) base="$2"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

merge_base=$(git merge-base "$base" HEAD)
unwrapped=$(git diff --name-only --diff-filter=AM "$merge_base" HEAD -- 'docs/1-WIP/' | grep -v '/\.gitkeep$' || true)

if [ -n "$unwrapped" ]; then
  echo "Unwrapped 1-WIP documents (run /wrap-context-docs before the PR leaves draft):" >&2
  echo "$unwrapped" | sed 's/^/  /' >&2
  exit 1
fi

echo "No unwrapped 1-WIP documents."
