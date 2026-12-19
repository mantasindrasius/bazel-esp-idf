#!/bin/sh
# Usage: flash_args_test.sh <idf_python> <flash_args.py> <flasher_args.json> <expected flash_args.json>
# flash_args.py turns IDF's flasher_args.json (hex offset strings, paths in the build tree) into
# flash_args.json: decimal offsets, image base names, ascending offsets.
set -eu
py=$1 script=$2 input=$3 expected=$4
out=${TEST_TMPDIR:-/tmp}/flash_args.json
"$py" "$script" "$input" "$out" || { echo "FAIL: flash_args.py exited non-zero"; exit 1; }
diff -u "$expected" "$out" || { echo "FAIL: flash_args.json differs from the expected output"; exit 1; }
echo "ok: flash_args.json has the decimal offsets 4096, 32768, 65536"
