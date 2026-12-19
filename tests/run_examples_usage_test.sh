#!/bin/sh
# The usage error of tests/run_examples.sh: an unknown example name exits 2.
set -eu

status=0
"$1" no_such_example >/dev/null 2>&1 || status=$?
if [ "$status" -ne 2 ]; then
  echo "expected exit 2 for an unknown example, got $status" >&2
  exit 1
fi
