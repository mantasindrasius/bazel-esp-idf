#!/bin/sh
# Regenerates the hashed Python locks that pip.parse(hub_name = "idf_pip") reads, one per host
# platform, from requirements.in under the pinned IDF constraints.
#
# Usage: update_locks.sh [--check]
#
# The locks are generated with uv (https://docs.astral.sh/uv/), which must be on the PATH; the
# generation needs network access to PyPI. --check regenerates into temporary files and compares
# them against the checked-in locks: it exits 1 and names every stale lock without writing
# anything. CI runs `update_locks.sh --check` as a step; the offline locks_test only checks the
# locks' integrity.
set -eu
cd "$(dirname "$0")"

check=""
if [ "${1:-}" = "--check" ]; then
  check=true
elif [ $# -gt 0 ]; then
  echo "usage: $0 [--check]" >&2
  exit 2
fi

command -v uv >/dev/null 2>&1 || {
  echo "FAIL: uv is not on the PATH; install it from https://docs.astral.sh/uv/" >&2
  exit 1
}

status=0

# compile <host> <uv-python-platform>
#   <host> is the lock file's host suffix (the rules_python platform key); <uv-python-platform>
#   is uv's --python-platform value for the same machine.
compile() {
  host=$1
  uv_platform=$2
  lock="requirements_lock_$host.txt"
  args="--python-version 3.12 --python-platform $uv_platform --generate-hashes
        --only-binary :all: --no-binary esptool --no-header -c constraints.txt -o"
  # shellcheck disable=SC2086 # the args are a word list on purpose
  if [ -n "$check" ]; then
    tmp=$(mktemp "${TMPDIR:-/tmp}/requirements_lock.XXXXXX")
    # shellcheck disable=SC2086
    uv pip compile $args "$tmp" requirements.in
    if cmp -s "$tmp" "$lock"; then
      echo "ok: $lock is current"
    else
      echo "FAIL: $lock is stale; run $0 to regenerate it" >&2
      status=1
    fi
    rm -f "$tmp"
  else
    # shellcheck disable=SC2086
    uv pip compile $args "$lock" requirements.in
    echo "wrote $lock"
  fi
}

compile linux_x86_64 x86_64-unknown-linux-gnu
compile linux_aarch64 aarch64-unknown-linux-gnu
compile macos_aarch64 aarch64-apple-darwin

exit $status
