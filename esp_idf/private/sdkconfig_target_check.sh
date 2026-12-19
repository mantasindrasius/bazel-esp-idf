#!/bin/sh
# Usage: sdkconfig_target_check.sh <sdkconfig> <chip>
# Fails when the project sdkconfig names a CONFIG_IDF_TARGET other than <chip>; the message names
# both values. An sdkconfig with no CONFIG_IDF_TARGET passes (the rule forces <chip>).
# TODO(pr-3): implement.
echo "sdkconfig_target_check: not implemented (TODO(pr-3))" >&2
exit 1
