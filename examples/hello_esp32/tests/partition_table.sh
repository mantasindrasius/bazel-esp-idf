#!/bin/sh
# Usage: partition_table.sh <idf_python> <gen_esp32part.py> <partition-table.bin> <entries>
# Decodes the partition table with ESP-IDF's own gen_esp32part and counts its entries.
set -eu
py=$1 gen=$2 table=$3 want=$4
csv=$("$py" "$gen" "$table" 2>&1) || { echo "FAIL: gen_esp32part could not decode $table: $csv"; exit 1; }
got=$(echo "$csv" | grep -v -e '^#' -e '^[[:space:]]*$' | wc -l | tr -d ' ')
[ "$got" = "$want" ] || { echo "FAIL: $table has $got entries, expected $want:"; echo "$csv"; exit 1; }
echo "ok: $table has $want entries"
echo "$csv"
