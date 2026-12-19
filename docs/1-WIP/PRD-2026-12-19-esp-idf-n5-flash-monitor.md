# Flash and monitor targets - PRD

**Date**: 2026-12-19
**PRD Type**: Enhancement

## Affected Features

- **Primary Feature**: [Flash and monitor](../features/flash-and-monitor.md) (new) - `bazel run` targets that flash a firmware and open its serial monitor
- **Related Feature**: [Firmware](../features/firmware.md) - `esp_idf_firmware` creates `<name>.flash` and `<name>.monitor`

## Summary

Every `esp_idf_firmware` target gets `<name>.flash` and `<name>.monitor`. Both run hermetic
Espressif tools (esptool, esp-idf-monitor) from the module's Python lock. No host Python or host
tool is used.

## Background

Design goal G7. The reference wraps `idf.py flash monitor` and uses the host Python. A user of this
module must flash and monitor without installing ESP-IDF, Python packages or a toolchain.

## Proposed Changes

### What's Changing

- `bazel run //:app.flash -- [esptool args]` writes the bootloader, the partition table and the app
  at the offsets of the firmware (`EspIdfFirmwareInfo.flash_args`), with
  `esptool --chip <chip> write-flash`. Extra arguments (for example `-p /dev/ttyUSB0`, `-b 921600`)
  go to esptool unchanged.
- `bazel run //:app.flash -- --dry-run` prints the esptool command and does not run it.
- `bazel run //:app.monitor -- [monitor args]` runs `esp_idf_monitor` with the firmware ELF and the
  chip's toolchain prefix, so panic backtraces are decoded.
- The targets exist for both build paths (source now, prebuilt when n6 lands), because they read
  only the firmware provider.

### What's Staying the Same

- `esp_idf_firmware`'s attributes and its other outputs.
- The tool versions: esptool and esp-idf-monitor are the versions in the `idf_pip` lock.

## Impact Analysis

### Technical Impact

- New `esp_idf/private/flash.bzl` with two executable rules and two launcher templates.
- Two calls added to the `esp_idf_firmware` macro.
- No new dependency: esptool and esp-idf-monitor are already in the lock (n2).

### User Impact

- New targets; no breaking change. No migration.

## Implementation Plan

1. Executable rules and launchers; `--dry-run` on the flash launcher.
2. Wire the two targets into the macro.
3. Tests: dry-run and `--help` on a fake firmware (root), dry-run through the macro (example).

## Acceptance Criteria

- [ ] `.flash --dry-run` prints `--chip <chip> write-flash` with every `flash_args` offset and file in ascending order ([Flash and monitor](../features/flash-and-monitor.md))
- [ ] Extra arguments reach esptool unchanged; `--dry-run` itself is not forwarded
- [ ] `.monitor --help` exits 0 and uses the hermetic esp-idf-monitor
- [ ] Every `esp_idf_firmware` has `.flash` and `.monitor` ([Firmware](../features/firmware.md))
- [ ] Tests passing: `//esp_idf/tests:flash_dry_run_test`, `//esp_idf/tests:monitor_help_test`, `examples/hello_esp32` `//:hello_esp32_src_flash_dry_run_test`

## References

### Affected Features (Complete List)

- [Flash and monitor](../features/flash-and-monitor.md) - new feature doc
- [Firmware](../features/firmware.md) - the generated targets

### Related Documentation

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md) G7
- Changeset: [2026-12-19-esp-idf-n5-flash-monitor.md](./2026-12-19-esp-idf-n5-flash-monitor.md)
