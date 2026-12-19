#!/bin/sh
# Usage: flash_dry_run.sh <flash launcher> <bootloader> <partition table> <app> [<chip>]
# `<launcher> --dry-run -p /dev/ttyUSB0` prints the esptool write-flash command with the chip's
# offsets and the firmware's files, passes -p through, and runs nothing.
set -eu
flash=$1 bootloader=$2 table=$3 app=$4 chip=${5:-esp32}
out=$("$flash" --dry-run -p /dev/ttyUSB0 2>&1) || { echo "FAIL: --dry-run exited non-zero: $out"; exit 1; }
want="--chip $chip write-flash 0x1000 [^ ]*$bootloader 0x8000 [^ ]*$table 0x10000 [^ ]*$app -p /dev/ttyUSB0"
echo "$out" | grep -Eq -- "-m esptool $want" || { echo "FAIL: the dry run does not print 'esptool $want':"; echo "$out"; exit 1; }
echo "ok: $out"
