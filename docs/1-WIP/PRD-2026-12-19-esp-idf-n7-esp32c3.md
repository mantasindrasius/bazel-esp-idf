# esp32c3 support - PRD

**Date**: 2026-12-19
**PRD Type**: Enhancement

## Affected Features

- **Primary Feature**: [Firmware](../features/firmware.md) - chips section: esp32c3 (riscv32) builds and boots on both paths
- **Related Feature**: [Firmware](../features/firmware.md) - several chips in one Bazel build

## Summary

`esp_idf_firmware(chip = "esp32c3", …)` builds on the source path and on the prebuilt path, and
both firmwares boot in QEMU. One `bazel build` can hold firmwares for different chips.

## Background

Design goal G3: esp32 (xtensa) and esp32c3 (riscv) build and boot in QEMU. The chip table makes
the chip data; this PRD makes the support a tested promise. Review Focus 2 of the plan asks for
proof that two chips in one build do not share a compiler.

## Proposed Changes

### What's Changing

- esp32c3 is a supported, booting chip on both paths (riscv32 gcc `esp-15.2.0_20251204`,
  `qemu-system-riscv32 -machine esp32c3`).
- A workspace may build esp32 and esp32c3 firmwares in one invocation; each build uses only its
  own chip's compiler.
- A new example, `examples/hello_esp32c3`.

### What's Staying the Same

- The API: `chip = "esp32c3"` is the only difference from an esp32 firmware.
- esp32c6 and esp32h2 stay build-only (n9).

## Impact Analysis

### Technical Impact

- A new example workspace. Rule code changes only if a chip-specific gap appears.
- No new dependency: the riscv32 gcc, the esp32c3 libs package and riscv32 QEMU come from n2, n6
  and n4.

### User Impact

- New chip; no breaking change; no migration.

## Implementation Plan

1. `examples/hello_esp32c3` with source and prebuilt firmwares and their boot tests.
2. The esp32 twin in the same workspace for the two-chip check.
3. Fix any chip-specific gap where it lives, with a test there.

## Acceptance Criteria

- [ ] `hello_esp32c3_src` is a riscv32 ELF (e_machine 243) with a valid esp32c3 image ([Firmware](../features/firmware.md))
- [ ] `hello_esp32c3_src` and `hello_esp32c3_pre` boot in QEMU: `ESP-IDF v6.1.1 2nd stage bootloader`, `Calling app_main()`, `Hello from bazel_esp_idf`
- [ ] esp32 and esp32c3 firmwares build in one `bazel test //...`: e_machine 94 and 243
- [ ] Tests passing: `examples/hello_esp32c3` `//:hello_esp32c3_src_elf_machine_test`, `//:hello_esp32c3_src_image_test`, `//:boot_test`, `//:hello_esp32c3_pre_elf_machine_test`, `//:boot_test_pre`, `//:two_chips_esp32_elf_machine_test`, `//:two_chips_esp32c3_elf_machine_test`

## References

### Affected Features (Complete List)

- [Firmware](../features/firmware.md) - chips section

### Related Documentation

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md) G3
- Changeset: [2026-12-19-esp-idf-n7-esp32c3.md](./2026-12-19-esp-idf-n7-esp32c3.md)
