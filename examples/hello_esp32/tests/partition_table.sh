#!/bin/sh
# Usage: partition_table.sh <idf_python> <gen_esp32part.py> <partition-table.bin> <entries>
# Decodes the partition table with ESP-IDF's own gen_esp32part and counts its entries.
# gen_esp32part reports its progress ("Parsing binary partition input...") on stderr and
# writes only the CSV to stdout, so the streams are kept apart: the count sees the CSV only.
set -eu
py=$1 gen=$2 table=$3 want=$4
err=${TEST_TMPDIR:-/tmp}/gen_esp32part.err
if ! csv=$("$py" "$gen" "$table" 2>"$err"); then
  cat "$err" >&2
  echo "FAIL: gen_esp32part could not decode $table"
  exit 1
fi
got=$(echo "$csv" | grep -v -e '^#' -e '^[[:space:]]*$' | wc -l | tr -d ' ')
[ "$got" = "$want" ] || { echo "FAIL: $table has $got entries, expected $want:"; echo "$csv"; exit 1; }
echo "ok: $table has $want entries"
echo "$csv"
