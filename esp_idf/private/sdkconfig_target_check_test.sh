#!/bin/sh
# Usage: sdkconfig_target_check_test.sh <check> <testdata dir>
# Review Focus 1: a project sdkconfig that names another target than `chip` fails the build with a
# message that names both values, and never builds silently for one of them.
set -eu
check=$1 data=$2
fail() { echo "FAIL: $*"; exit 1; }

if out=$("$check" "$data/sdkconfig_esp32c3.defaults" esp32 2>&1); then
  fail "an sdkconfig for esp32c3 passed the check for chip esp32: $out"
fi
echo "$out" | grep -q 'esp32c3' || fail "the mismatch message does not name the sdkconfig target esp32c3: $out"
echo "$out" | grep -Eq '(^|[^0-9a-z])esp32([^0-9a-z]|$)' || fail "the mismatch message does not name the chip esp32: $out"

out=$("$check" "$data/sdkconfig_esp32.defaults" esp32 2>&1) || fail "a matching sdkconfig failed the check: $out"
out=$("$check" "$data/sdkconfig_no_target.defaults" esp32 2>&1) || fail "an sdkconfig without CONFIG_IDF_TARGET failed the check: $out"

echo "ok: the target check rejects esp32c3 for esp32 and names both; accepts a match and no target"
