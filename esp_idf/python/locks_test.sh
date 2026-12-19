#!/bin/sh
# Usage: locks_test.sh <lock>...  (the hashed Python locks, one per host platform)
# Offline checks of the locks that pip.parse(hub_name = "idf_pip") reads:
#   - there is one lock for each host: linux_x86_64, linux_aarch64, macos_aarch64;
#   - every requirement is pinned with `==` and carries at least one --hash=sha256:;
#   - every host locks the same set of packages;
#   - the packages the ESP-IDF build runs are present (esptool, esp-idf-kconfig, esp-idf-monitor,
#     idf-component-manager, esp-idf-size).
# `update_locks.sh --check` (uv, network) proves the locks are current; CI runs it, not this test.
set -eu
fail() { echo "FAIL: $*"; exit 1; }
[ $# -gt 0 ] || fail "no lock files: expected requirements_lock_{linux_x86_64,linux_aarch64,macos_aarch64}.txt"

for host in linux_x86_64 linux_aarch64 macos_aarch64; do
  found=""
  for lock in "$@"; do
    case "$lock" in */requirements_lock_$host.txt) found=$lock ;; esac
  done
  [ -n "$found" ] || fail "no lock for host $host"
done

first_set=""
for lock in "$@"; do
  # One record per requirement: "name==version" followed by its hash count.
  records=$(awk '
    /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
    /^[A-Za-z0-9]/ { if (name != "") print name, hashes; name = $1; hashes = 0; next }
    /--hash=sha256:/ { hashes++ }
    END { if (name != "") print name, hashes }
  ' "$lock")
  [ -n "$records" ] || fail "$lock pins no package"
  echo "$records" | while read -r req hashes; do
    case "$req" in *==*) ;; *) echo "FAIL: $lock: '$req' is not pinned with ==" && exit 1 ;; esac
    [ "$hashes" -gt 0 ] || { echo "FAIL: $lock: $req has no --hash=sha256:"; exit 1; }
  done
  set_now=$(echo "$records" | awk '{ split($1, p, "=="); print tolower(p[1]) }' | sort)
  for pkg in esptool esp-idf-kconfig esp-idf-monitor idf-component-manager esp-idf-size; do
    echo "$set_now" | grep -qx "$pkg" || fail "$lock does not lock $pkg"
  done
  if [ -z "$first_set" ]; then
    first_set=$set_now first_lock=$lock
  elif [ "$set_now" != "$first_set" ]; then
    fail "$lock and $first_lock lock different package sets"
  fi
done
echo "ok: $# locks, every requirement pinned and hashed, same package set"
