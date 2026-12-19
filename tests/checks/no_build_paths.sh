#!/bin/sh
# Usage: no_build_paths.sh <elf>   — the ELF embeds no path of the machine or the sandbox that built it.
# Looks for the markers of the Bazel build that produced the file — execroot, sandbox, bazel-out
# and linux-sandbox — anywhere in the file (strings, DWARF): a reproducible ESP-IDF build maps its
# paths, so none of them may appear.
#
# Generic host path prefixes (/home/, /Users/) are deliberately not checked: ESP-IDF v6.1.1 ships
# prebuilt archives whose debug info carries the paths of the machines Espressif built them on
# (components/xtensa/esp32/libxt_hal.a has /Users/igrokhotkov/..., components/esp_phy/lib/*/libphy.a
# has /home/lxf/...), and those blobs are linked into every firmware. A path of the build machine
# itself always comes with one of the checked markers. The Bazel output base —
# ~/.cache/bazel/_bazel_<user>/… on Linux, /private/var/tmp/_bazel_<user>/… on macOS — contains
# none of those markers, so it is covered by the _bazel_ marker: external repositories
# (esp_idf_src, the compiler archives, the Python interpreter) live there. The proof that the
# build embeds nothing of its host is tests/source_build_stripped_path.sh: the same .bin sha256
# with a stripped PATH.
set -eu
file=$1
magic=$(od -An -tx1 -N4 "$file" | tr -d ' \n')
[ "$magic" = "7f454c46" ] || { echo "not an ELF file: $file (magic '$magic')"; exit 1; }
pattern='/execroot/|/sandbox/|linux-sandbox|bazel-out|/tmp/bazel|_bazel_'
if grep -a -q -E "$pattern" "$file"; then
  echo "build path embedded in $file:"; grep -a -o -E "[^[:cntrl:] ]*($pattern)[^[:cntrl:] ]*" "$file" | sort -u | head -5
  exit 1
fi
echo "ok: $file embeds no build path"
