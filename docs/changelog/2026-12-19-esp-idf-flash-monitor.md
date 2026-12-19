# Flash and monitor `bazel run` targets for every firmware

**Date:** 2026-12-19
**Feature:** Flash and monitor

Every `esp_idf_firmware` target now comes with two `bazel run` targets. `<name>.flash` writes the
firmware to a board with the hermetic esptool — `idf_python -m esptool --chip <chip> write-flash`,
one offset → image pair per entry of the firmware's `flash_args` in ascending offset order (esp32:
bootloader `0x1000`, partition table `0x8000`, app `0x10000`) — and `<name>.monitor` opens the
serial monitor with the hermetic esp-idf-monitor, decoding panic backtraces with the chip's own
toolchain prefix. Both tools run through `//esp_idf/private:idf_python` from the `idf_pip` lock
(esptool v5's `write-flash` spelling); no host Python, esptool or toolchain is used, and the
launchers read only the firmware's `EspIdfFirmwareInfo` (plus the chip's toolchain bundle for the
monitor), so the targets work on both build paths. `bazel run :<name>.flash -- --dry-run` prints
the exact esptool command line and runs nothing; extra arguments (`-p /dev/ttyUSB0`, `-b 921600`)
pass through to the tool unchanged, after the firmware files. The rules are
`esp_idf_flash` and `esp_idf_monitor` in `esp_idf/private/flash.bzl`, created by the
`esp_idf_firmware` macro for every firmware; the consumer surface is in `README.md` and
`docs/features/flash-and-monitor.md`. CI has no serial device: `//esp_idf/tests:flash_dry_run_test`,
`//esp_idf/tests:monitor_help_test` and `examples/hello_esp32`
`//:hello_esp32_src_flash_dry_run_test` prove the command line and the monitor start; the serial
link itself is a recorded future enhancement
(`docs/todo/2026-12-19-esp-idf-real-device-flash-check.md`).
