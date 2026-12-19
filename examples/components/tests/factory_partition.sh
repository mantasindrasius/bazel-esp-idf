#!/bin/sh
# Usage: factory_partition.sh <idf_python> <gen_esp32part.py> <partition-table.bin>
# The custom table decodes, and its factory app is at 0x10000 with size 2 MB (0x200000).
set -eu
csv=$("$1" "$2" "$3" 2>&1) || { echo "FAIL: gen_esp32part could not decode $3: $csv"; exit 1; }
echo "$csv" | grep -Eq '^factory,app,factory,0x10000,2M' || { echo "FAIL: no factory app at 0x10000 of 2M:"; echo "$csv"; exit 1; }
echo "ok: factory app at 0x10000, 2M"
