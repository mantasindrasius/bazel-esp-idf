# Prebuilt build path - PRD

**Date**: 2026-12-19
**PRD Type**: Enhancement

## Affected Features

- **Primary Feature**: [Firmware](../features/firmware.md) - new "Prebuilt path" section: `esp_idf_firmware` without `sdkconfig`
- **Related Feature**: [Firmware](../features/firmware.md) - examples: `hello_esp32_pre` replaces the legacy IDF-5 example

## Summary

`esp_idf_firmware` without an `sdkconfig` attribute builds the app natively in Bazel and links it
against Espressif's prebuilt ESP-IDF v6.1.1 libraries (arduino-esp32 4.0.0 `<chip>-libs`). It is
fast and incremental. The old IDF-5 example is removed.

## Background

Design goals G4 (pre-download what is available, compile the rest) and G2 (ESP-IDF v6.1.1). The
source path (n3) needs a project `sdkconfig` and ~60 s per cold build. Most apps use the default
configuration and want per-file incremental builds.

## Proposed Changes

### What's Changing

- **The path is chosen by one attribute.** No `sdkconfig` → prebuilt path; `sdkconfig` → source
  path. The same macro, the same outputs (`EspIdfFirmwareInfo`).
- **Four chips**: esp32, esp32c3, esp32c6, esp32h2, each from its `<chip>-libs-4.0.0.zip`, pinned
  with `sha256`. The configuration is the package's own `sdkconfig` (for esp32c6 that includes
  Zigbee end-device support).
- **Outputs**: ELF, app `.bin`, bootloader `.bin`, partition table `.bin` (IDF's default single-app
  table), and `flash_args` with the chip's offsets.
- **The legacy example goes away.** `examples/esp_idf_legacy` (IDF 5.5) is deleted;
  `examples/hello_esp32:hello_esp32_pre` (IDF 6.1.1) replaces it. Apps use the IDF 6 log API.

### What's Staying the Same

- The source path and its attributes.
- `.flash`, `.monitor` and `esp_idf_qemu_test` work on both paths without change.

## Impact Analysis

### Technical Impact

- New repo rule that generates each package's BUILD from its `flags/*`.
- New build rule for the prebuilt path; the macro's no-`sdkconfig` branch.
- Four pinned archives (the design's approved package set). The bootloader source is decided in
  Green (the packages ship none); a new archive would need the developer's approval.

### User Impact

- A firmware without `sdkconfig` now builds (before this, it failed at analysis with "not available yet").
- Not supported on this path: managed components and a custom `sdkconfig` (use the source path).
- Breaking for nobody outside the repo: `examples/esp_idf_legacy` was never a public API.

## Implementation Plan

1. BUILD generator as a pure, unit-tested function; repo rule; four pinned repos.
2. Build rule: native link, image, partition table, bootloader; macro branch.
3. `hello_esp32_pre` with ELF, image, symbol and QEMU boot tests; delete the legacy example.

## Acceptance Criteria

- [ ] `esp_idf_firmware` without `sdkconfig` builds an esp32 firmware whose ELF is e_machine 94 and whose app image is valid ([Firmware](../features/firmware.md))
- [ ] The firmware defines `app_main`, `call_start_cpu0` and `esp_log` (IDF 6 API)
- [ ] It boots in QEMU: `ESP-IDF v6.1.1 2nd stage bootloader`, `Calling app_main()`, `Hello from bazel_esp_idf`
- [ ] The libs BUILD files are generated, not hand-written; the generator has a unit test
- [ ] `examples/esp_idf_legacy` is gone; nothing stable refers to it as current
- [ ] Tests passing: `//esp_idf/private:libs_build_test`, `examples/hello_esp32` `//:hello_esp32_pre_elf_machine_test`, `//:hello_esp32_pre_image_test`, `//:hello_esp32_pre_symbols_test`, `//:boot_test_pre`

## References

### Affected Features (Complete List)

- [Firmware](../features/firmware.md) - prebuilt path section; examples

### Related Documentation

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md) §5, §11.2
- Changeset: [2026-12-19-esp-idf-n6-prebuilt-path.md](./2026-12-19-esp-idf-n6-prebuilt-path.md)
