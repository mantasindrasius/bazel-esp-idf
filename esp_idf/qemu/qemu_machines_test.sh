#!/bin/sh
# Usage: qemu_machines_test.sh <qemu-system-xtensa> <qemu-system-riscv32>
# The QEMU binaries built from source know the Espressif machines and are version 9.2.2.
set -eu
xtensa=$1 riscv32=$2
fail() { echo "FAIL: $*"; exit 1; }
for q in "$xtensa" "$riscv32"; do
  v=$("$q" --version 2>&1) || fail "$q --version exited non-zero: $v"
  echo "$v" | grep -q 'version 9\.2\.2' || fail "$q is not QEMU 9.2.2: $v"
done
m=$("$xtensa" -machine help 2>&1) || fail "$xtensa -machine help exited non-zero: $m"
echo "$m" | grep -Eq '^esp32[[:space:]]' || fail "$xtensa has no esp32 machine: $m"
m=$("$riscv32" -machine help 2>&1) || fail "$riscv32 -machine help exited non-zero: $m"
echo "$m" | grep -Eq '^esp32c3[[:space:]]' || fail "$riscv32 has no esp32c3 machine: $m"
echo "ok: QEMU 9.2.2 with machines esp32 (xtensa) and esp32c3 (riscv32)"
