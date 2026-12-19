#!/bin/sh
# Usage: sdkconfig_target_check.sh <sdkconfig> <chip>
# Fails when the project sdkconfig names a CONFIG_IDF_TARGET other than <chip>; the message names
# both values. An sdkconfig with no CONFIG_IDF_TARGET passes (the rule forces <chip>).
set -eu
sdkconfig=$1
chip=$2

[ -f "$sdkconfig" ] || {
  echo "sdkconfig_target_check: no sdkconfig file at $sdkconfig" >&2
  exit 1
}

# The last CONFIG_IDF_TARGET wins in ESP-IDF's kconfig; a commented-out line (# CONFIG_IDF_TARGET=...)
# does not count.
target=$(sed -n 's/^[[:space:]]*CONFIG_IDF_TARGET="\([^"]*\)".*/\1/p' "$sdkconfig" | tail -n 1)
[ -n "$target" ] || exit 0

if [ "$target" != "$chip" ]; then
  echo "sdkconfig_target_check: the project sdkconfig $sdkconfig sets CONFIG_IDF_TARGET=\"$target\", but the firmware builds for chip \"$chip\"" >&2
  exit 1
fi
