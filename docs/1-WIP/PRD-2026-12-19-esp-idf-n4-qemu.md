# QEMU boot tests - PRD

**Date**: 2026-12-19
**PRD Type**: Enhancement

## Affected Features

- **Primary Feature**: [QEMU tests](../features/qemu-tests.md) (new) - `esp_idf_qemu_test` boots a
  firmware in Espressif's QEMU, built from source
- **Related Feature**: [Firmware](../features/firmware.md) - `EspIdfFirmwareInfo` is the input

## Summary

A user writes `esp_idf_qemu_test(name, firmware, expect = [...], timeout_s = 30)`. The test boots
the firmware in QEMU and passes when every expected UART line appears in order.

## Background

Design G3 and G12: esp32 and esp32c3 must boot in CI. The prebuilt Espressif QEMU needs 14+ host
shared libraries, so the module builds QEMU from source with hermetic dependencies (§8).

## Proposed Changes

### What's Changing
- New rule `esp_idf_qemu_test` in `@bazel_esp_idf//esp_idf:defs.bzl`.
- Supported chips: esp32 (`qemu-system-xtensa`), esp32c3 (`qemu-system-riscv32`).
- esp32c6 and esp32h2: an analysis error that names the chip (QEMU has no machine for them).
- On failure the test prints the UART log and the first missing line.
- QEMU `esp-develop-9.2.2-20260417`, built from source, no display, audio or network.

### What's Staying the Same
- `esp_idf_firmware` and its outputs.

## Impact Analysis

### Technical Impact
- New pinned source archives: Espressif QEMU, glib, pixman, zlib (libgcrypt if the esp32 machine
  needs it). If one cannot be built hermetically, the work stops for the developer's decision.
- First QEMU build is long; it is cached.

### User Impact
- New public test rule; no change to existing rules.

## Implementation Plan
1. Spike: QEMU and its dependencies from source on Linux x86_64 and macOS arm64.
2. QEMU targets; the runner; the rule.
3. Boot test for `examples/hello_esp32`.

## Acceptance Criteria
- [ ] `hello_esp32` boots: bootloader line, `Calling app_main()`, the app's own log line
- [ ] A missing line fails within the timeout and prints the UART log
- [ ] esp32c6 / esp32h2 fail at analysis with the chip named
- [ ] No host library loaded by the QEMU binaries
- [ ] Tests passing for [QEMU tests](../features/qemu-tests.md)

## References

### Affected Features (Complete List)
- [QEMU tests](../features/qemu-tests.md) - new
- [Firmware](../features/firmware.md) - consumer of `EspIdfFirmwareInfo`

### Related Documentation
- Design §8: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
