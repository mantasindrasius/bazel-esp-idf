#!/bin/sh
# Usage: esp_image.sh <file> <chip> [offset]
#   chip:   esp32 | esp32c3 | esp32c6 | esp32h2 | esp8266
# Copied from bazel_cc_hermetic (tests/checks/esp_image.sh at c924475); the riscv chips added.
#   offset: where the image starts in <file> (decimal or 0x hex; default 0)
#
# Checks an Espressif application image (the bin_image format the Espressif
# flash tooling writes):
#   byte 0      magic 0xE9
#   byte 1      segment count (1..16)
#   byte 2      SPI flash mode (0 qio, 1 qout, 2 dio, 3 dout)
#   byte 3      flash size (high nibble) | flash frequency (low nibble)
#   bytes 4..7  entry point, little-endian (non-zero)
#   every chip but esp8266: a 16-byte extended header follows (bytes 8..23); byte 23 = 1 means a SHA-256 of
#               the image is appended after the checksum
#   then <segment count> segments: 4-byte load address, 4-byte length (LE), <length> data bytes
#   then padding so that the checksum byte ends a 16-byte block, then the checksum byte:
#               0xEF XOR every data byte of every segment
#   esp32 with hash: 32 more bytes (the SHA-256; its presence is checked, not its value)
# Uses only od and awk (POSIX), so it runs on Linux and macOS.
set -eu
file=$1 chip=$2 offset=${3:-0}
case "$chip" in esp32 | esp32c3 | esp32c6 | esp32h2) ext=16 ;; esp8266) ext=0 ;; *) echo "unknown chip: $chip"; exit 2 ;; esac
offset=$(printf '%d' "$offset")
size=$(wc -c < "$file" | tr -d ' ')
[ "$offset" -lt "$size" ] || { echo "offset $offset is past the end of $file ($size bytes)"; exit 1; }

od -An -v -tu1 -j "$offset" "$file" | awk -v ext="$ext" -v file="$file" -v off="$offset" '
  function bxor(a, b,   r, bit) { r = 0; bit = 1; while (a > 0 || b > 0) { if ((a % 2) != (b % 2)) r += bit; a = int(a / 2); b = int(b / 2); bit *= 2 } return r }
  function u32(o) { return b[o] + 256 * b[o + 1] + 65536 * b[o + 2] + 16777216 * b[o + 3] }
  { for (i = 1; i <= NF; i++) b[n++] = $i }
  END {
    if (b[0] != 233) { printf "no ESP image at offset %d of %s: magic 0x%02x, want 0xe9\n", off, file, b[0]; exit 1 }
    segs = b[1]
    if (segs < 1 || segs > 16) { printf "bad segment count %d\n", segs; exit 1 }
    if (b[2] > 3) { printf "bad flash mode %d\n", b[2]; exit 1 }
    entry = u32(4)
    if (entry == 0) { print "entry point is 0"; exit 1 }
    pos = 8 + ext
    hash = (ext > 0 && b[23] == 1)
    sum = 239
    for (s = 0; s < segs; s++) {
      if (pos + 8 > n) { printf "segment %d header past the end\n", s; exit 1 }
      len = u32(pos + 4); pos += 8
      if (pos + len > n) { printf "segment %d (%d bytes) runs past the end\n", s, len; exit 1 }
      for (i = 0; i < len; i++) sum = bxor(sum, b[pos + i])
      pos += len
    }
    while ((pos + 1) % 16 != 0) pos++
    if (pos >= n) { print "checksum byte past the end"; exit 1 }
    if (b[pos] != sum) { printf "checksum 0x%02x, computed 0x%02x\n", b[pos], sum; exit 1 }
    if (hash && pos + 1 + 32 > n) { print "SHA-256 announced but missing"; exit 1 }
    printf "ok: %s @0x%x is an ESP image: %d segments, entry 0x%08x, checksum 0x%02x%s\n", file, off, segs, entry, sum, hash ? ", sha256 appended" : ""
  }'
