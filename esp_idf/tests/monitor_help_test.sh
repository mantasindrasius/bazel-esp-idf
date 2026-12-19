#!/bin/sh
# Usage: monitor_help_test.sh <monitor launcher>
# The monitor launcher starts esp_idf_monitor: `--help` exits 0 and prints its usage.
set -eu
out=$("$1" --help 2>&1) || { echo "FAIL: --help exited non-zero: $out"; exit 1; }
echo "$out" | grep -qi 'usage' || { echo "FAIL: --help printed no usage: $out"; exit 1; }
echo "ok: the monitor launcher prints esp_idf_monitor's usage"
