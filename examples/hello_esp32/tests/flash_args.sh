#!/bin/sh
# Usage: flash_args.sh <flash_args.json> <offset>=<image>...
# Every decimal offset maps to the named image in the firmware's flash_args.json.
set -eu
json=$1; shift
[ -s "$json" ] || { echo "FAIL: $json is empty"; exit 1; }
for pair in "$@"; do
  offset=${pair%%=*} image=${pair#*=}
  grep -q "\"$offset\": \"$image\"" "$json" || { echo "FAIL: $json does not map $offset to $image:"; cat "$json"; exit 1; }
done
echo "ok: $json maps $*"
