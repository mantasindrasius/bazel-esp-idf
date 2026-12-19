#!/bin/sh
# Usage: qemu_runner_test.sh <idf_python> <qemu_runner.py> <fake_qemu.sh> <uart_hello.txt> <image>
# The QEMU runner against a fake emulator: ordered expects pass; a missing expect fails within the
# timeout and prints the UART log; expects out of order fail.
set -eu
py=$1 runner=$2 qemu=$3 uart=$4 image=$5
export FAKE_UART=$uart
fail() { echo "FAIL: $*"; exit 1; }
run() { "$py" "$runner" --qemu "$qemu" --machine esp32 --flash "4096=$image" --flash "65536=$image" "$@"; }

out=$(run --timeout 10 --expect "2nd stage bootloader" --expect "Calling app_main()" \
  --expect "Hello from bazel_esp_idf" 2>&1) || fail "the ordered expects did not pass: $out"

start=$(date +%s)
if out=$(run --timeout 3 --expect "Hello from bazel_esp_idf" --expect "never printed" 2>&1); then
  fail "a missing expect passed: $out"
fi
[ $(($(date +%s) - start)) -lt 15 ] || fail "a missing expect did not fail within the timeout"
echo "$out" | grep -q 'never printed' || fail "the failure does not name the missing expect: $out"
echo "$out" | grep -q 'Hello from bazel_esp_idf' || fail "the failure does not print the UART log: $out"

if out=$(run --timeout 3 --expect "Hello from bazel_esp_idf" --expect "2nd stage bootloader" 2>&1); then
  fail "expects out of order passed: $out"
fi
echo "ok: ordered expects pass; a missing or out-of-order expect fails and prints the UART log"
