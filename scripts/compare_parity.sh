#!/bin/sh
# Compares the outputs of the Bazel source path and the idf.py build of the same project.
#
# Usage: scripts/compare_parity.sh <bazel dir> <idf.py dir>
#   Both directories hold the same three images under their role names:
#   bootloader.bin, partition-table.bin and app.bin (optionally app.elf and the other
#   .elf files for the fallback). For every .bin it prints both sha256 and
#   `identical` or `differs`. Exit 0 only when every .bin is byte-identical, or when
#   every differing .bin has an ELF on both sides whose section sizes and global
#   symbol set are equal — then the fallback report names the sections and symbols
#   compared and the exit is 0 with a `fallback: … equal` line. A differing .bin with
#   no comparable ELF, or differing sections/symbols, exits 1. A missing file exits 2
#   and names it. POSIX sh; runs on Linux and macOS (sha256sum or shasum).
set -u

[ $# -eq 2 ] || { echo "usage: $0 <bazel dir> <idf.py dir>" >&2; exit 2; }
bazel_dir=$1
idf_dir=$2

sha() { # <file> — the sha256 of a file, on Linux (sha256sum) or macOS (shasum)
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

readelf_bin() { # the ELF reader, whichever the environment provides
  for tool in readelf xtensa-esp-elf-readelf xtensa-esp32-elf-readelf llvm-readelf; do
    if command -v "$tool" >/dev/null 2>&1; then
      command -v "$tool"
      return 0
    fi
  done
  # The ESP-IDF toolchains ship their own readelf under a triple name; find any of them.
  for dir in $(echo "$PATH" | tr ':' ' '); do
    for candidate in "$dir"/*readelf; do
      if [ -x "$candidate" ]; then
        echo "$candidate"
        return 0
      fi
    done
  done
  return 1
}

# section_sizes <readelf> <elf> — "name size" per section, sorted by name
section_sizes() {
  "$1" -S -W "$2" | awk '$1 == "[" && $3 ~ /^\./ {print $3, $7}' | sort
}

# global_symbols <readelf> <elf> — the names of the defined global symbols, sorted
global_symbols() {
  "$1" -s -W "$2" | awk '$5 == "GLOBAL" && $7 != "UND" {print $8}' | sort -u
}

missing=0
for f in bootloader.bin partition-table.bin app.bin; do
  if [ ! -f "$bazel_dir/$f" ]; then
    echo "missing: $bazel_dir/$f" >&2
    missing=1
  fi
  if [ ! -f "$idf_dir/$f" ]; then
    echo "missing: $idf_dir/$f" >&2
    missing=1
  fi
done
[ "$missing" -eq 0 ] || exit 2

readelf=$(readelf_bin) || {
  echo "fallback needs an ELF reader (readelf); none found on PATH" >&2
  exit 1
}

differing=""
for f in bootloader.bin partition-table.bin app.bin; do
  b=$(sha "$bazel_dir/$f")
  i=$(sha "$idf_dir/$f")
  if cmp -s "$bazel_dir/$f" "$idf_dir/$f"; then
    echo "$f $b $i identical"
  else
    echo "$f $b $i differs"
    differing="$differing $f"
  fi
done

[ -n "$differing" ] || exit 0

rc=0
echo "fallback: the differing .bin(s) are compared by ELF structure (section sizes and global symbols)"
work=$(mktemp -d "${TMPDIR:-/tmp}/parity.XXXXXX")
trap 'rm -rf "$work"' EXIT INT TERM
for f in $differing; do
  elf=${f%.bin}.elf
  be=$bazel_dir/$elf
  ie=$idf_dir/$elf
  if [ ! -f "$be" ] || [ ! -f "$ie" ]; then
    [ -f "$be" ] || echo "fallback: $be missing — cannot compare the structure of $f"
    [ -f "$ie" ] || echo "fallback: $ie missing — cannot compare the structure of $f"
    rc=1
    continue
  fi
  section_sizes "$readelf" "$be" > "$work/bazel.sections"
  section_sizes "$readelf" "$ie" > "$work/idf.sections"
  global_symbols "$readelf" "$be" > "$work/bazel.symbols"
  global_symbols "$readelf" "$ie" > "$work/idf.symbols"
  if ! diff -u "$work/bazel.sections" "$work/idf.sections" > "$work/sections.diff"; then
    echo "fallback: $elf section sizes differ:" >&2
    cat "$work/sections.diff" >&2
    rc=1
  fi
  if ! diff -u "$work/bazel.symbols" "$work/idf.symbols" > "$work/symbols.diff"; then
    echo "fallback: $elf global symbols differ:" >&2
    cat "$work/symbols.diff" >&2
    rc=1
  fi
done

if [ "$rc" -eq 0 ]; then
  echo "fallback: equal — every differing .bin has an ELF with equal section sizes and the same global symbols"
fi
exit "$rc"
