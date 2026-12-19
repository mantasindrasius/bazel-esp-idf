#!/bin/sh
# Usage: no_build_paths.sh <elf>   — the ELF embeds no path of the machine or the sandbox that built it.
# Looks for /home/, /Users/, /tmp/, execroot, sandbox and bazel-out anywhere in the file (strings,
# DWARF): a reproducible ESP-IDF build maps its paths, so none of them may appear.
set -eu
file=$1
magic=$(od -An -tx1 -N4 "$file" | tr -d ' \n')
[ "$magic" = "7f454c46" ] || { echo "not an ELF file: $file (magic '$magic')"; exit 1; }
pattern='/home/|/Users/|/tmp/|/execroot/|/sandbox/|bazel-out/'
if grep -a -q -E "$pattern" "$file"; then
  echo "build path embedded in $file:"; grep -a -o -E "[^[:cntrl:] ]*($pattern)[^[:cntrl:] ]*" "$file" | sort -u | head -5
  exit 1
fi
echo "ok: $file embeds no build path"
