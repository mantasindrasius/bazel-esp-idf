#!/bin/sh
# Usage: sh tests/compare_parity_test.sh   (from anywhere)
# scripts/compare_parity.sh <bazel dir> <idf.py dir> on fixtures:
#   identical outputs  → exit 0, each of the 3 .bin files reported "identical";
#   a differing app.bin → reported "differs", the fallback (ELF section sizes and global symbols)
#                          runs and, with no ELF to compare, fails and names the missing ELF;
#   a missing file      → exit 2 and names it.
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
compare=$root/scripts/compare_parity.sh
data=$root/tests/testdata/parity
fail() { echo "FAIL: $*"; exit 1; }
[ -f "$compare" ] || fail "scripts/compare_parity.sh does not exist"

out=$(sh "$compare" "$data/bazel" "$data/idf_same" 2>&1) || fail "identical outputs exited non-zero: $out"
for f in bootloader.bin partition-table.bin app.bin; do
  echo "$out" | grep -Eq "^$f .*identical$" || fail "identical outputs: no '$f … identical' line: $out"
done

if out=$(sh "$compare" "$data/bazel" "$data/idf_diff" 2>&1); then fail "a differing app.bin without ELFs passed: $out"; fi
echo "$out" | grep -Eq '^app\.bin .*differs$' || fail "a differing app.bin is not reported 'differs': $out"
echo "$out" | grep -q 'fallback' || fail "a differing app.bin does not start the fallback: $out"
echo "$out" | grep -q 'app\.elf' || fail "the fallback does not name the missing app.elf: $out"

empty=$(mktemp -d); trap 'rm -rf "$empty"' EXIT
sh "$compare" "$data/bazel" "$empty" >/dev/null 2>&1; code=$?
[ "$code" = 2 ] || fail "a missing file exited $code, expected 2"

echo "ok: identical, differs-with-fallback and missing-file cases"
