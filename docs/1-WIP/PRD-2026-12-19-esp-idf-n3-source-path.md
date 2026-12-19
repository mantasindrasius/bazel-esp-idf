# esp_idf_firmware — source path - PRD

**Date**: 2026-12-19
**PRD Type**: Enhancement

## Affected Features

- **Primary Feature**: [Firmware](../features/firmware.md) (new) - `esp_idf_firmware` builds ESP-IDF
  v6.1.1 firmware from source when the target has an `sdkconfig`

## Summary

A user writes `esp_idf_firmware(name, chip = "esp32", srcs, sdkconfig = "sdkconfig.defaults")` and
gets the app `.bin`, the ELF, the bootloader and the partition table, built by the real IDF CMake
build, with no host tools.

## Background

The reference wraps `idf.py` with the host Python, pip and git. This module runs the same IDF build
inside Bazel, hermetically (design §4 approach C, §7).

## Proposed Changes

### What's Changing
- New rule `esp_idf_firmware` in `@bazel_esp_idf//esp_idf:defs.bzl`; with `sdkconfig` it takes the
  source path.
- New provider `EspIdfFirmwareInfo` (`chip`, `elf`, `app_bin`, `bootloader_bin`,
  `partition_table_bin`, `flash_args`). Later features (QEMU tests, flash, parity) read only it.
- `CONFIG_APP_REPRODUCIBLE_BUILD=y` and `CONFIG_IDF_TARGET="<chip>"` are always forced.
- A project `sdkconfig` that names another chip fails the build; the message names both chips.
- Generated targets: `:<name>` (the `.bin` files), `:<name>.elf`.
- First chip: esp32.

### What's Staying the Same
- Without `sdkconfig` the rule fails with a clear message until the prebuilt path lands (n6).
- No flash, monitor or QEMU targets yet.

## Impact Analysis

### Technical Impact
- One `rules_foreign_cc` `cmake()` action per firmware, about 60 s cold.
- Downloads the IDF v6.1.1 release zip once (pinned with sha256).

### User Impact
- New public API. Attribute names: `name`, `chip`, `srcs`, `sdkconfig`.
- The build works on a host with no git, Python, cmake or ninja on `PATH`, and gives the same bytes.

## Implementation Plan
1. `esp_idf_src` repo, toolchain bundle, project tree.
2. The CMake action; the target check; outputs → `EspIdfFirmwareInfo`.
3. `examples/hello_esp32`; CI checks for a stripped `PATH` and the rebuild scope.

## Acceptance Criteria
- [ ] `examples/hello_esp32:hello_esp32_src` is an esp32 ELF (e_machine 94) with a valid app image
- [ ] Partition table with 3 entries; flash offsets 0x1000, 0x8000, 0x10000
- [ ] No host path in the ELF
- [ ] sdkconfig/chip mismatch fails with both names in the message
- [ ] Same `.bin` with a stripped host `PATH`; the action re-runs only when its inputs change
- [ ] Tests passing for [Firmware](../features/firmware.md)

## References

### Affected Features (Complete List)
- [Firmware](../features/firmware.md) - new

### Related Documentation
- Design §5–§7: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
- Plan Review Focus 1, 3, 4: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md)
