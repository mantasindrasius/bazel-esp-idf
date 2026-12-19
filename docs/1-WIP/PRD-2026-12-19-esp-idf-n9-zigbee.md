# Zigbee on esp32c6 and esp32h2 - PRD

**Date**: 2026-12-19
**PRD Type**: Enhancement

## Affected Features

- **Primary Feature**: [Zigbee](../features/zigbee.md) (new) — Zigbee end device and coordinator
  firmware with the ESP Zigbee SDK
- **Related Feature**: [Firmware](../features/firmware.md) — esp32c6 and esp32h2 are build-only
  chips (no QEMU machine)

## Summary

A consumer can build Zigbee firmware with `esp_idf_firmware`: an end device on esp32c6 with the
prebuilt libraries, and a coordinator on esp32h2 from source with the Zigbee libraries pinned as
managed components. Both build; neither boots in CI.

## Background

The reference wrapper installs SDKs such as Zigbee automatically. This module adds the ESP Zigbee
SDK first (design G10). Zigbee needs the 802.15.4 radio, which esp32c6 and esp32h2 have. Espressif
QEMU has no machine for these chips.

## Proposed Changes

### What's Changing

- **End device (ZED) on esp32c6, prebuilt path**: no `sdkconfig`. The `esp32c6-libs-4.0.0`
  package already has `CONFIG_ZB_ENABLED=y`, `CONFIG_ZB_ZED=y` and the `esp-zigbee` libraries.
- **Coordinator (ZC) on esp32h2, source path**: a project `sdkconfig.defaults` with
  `CONFIG_ZB_ENABLED=y` and `CONFIG_ZB_ZCZR=y`; `espressif/esp-zigbee-lib` and
  `espressif/esp-zboss-lib` as `managed_components`, pinned in `dependencies.lock`.
- **Two example workspaces** that a consumer can copy: `examples/zigbee_ed_esp32c6`,
  `examples/zigbee_zc_esp32h2`.
- **Build-only is explicit**: an `esp_idf_qemu_test` on either firmware fails at analysis and
  names the chip.

### What's Staying the Same

- No new rule or attribute. The SDK comes through the existing paths and managed components.
- esp32 and esp32c3 behaviour does not change.
- Matter, RainMaker and ADF stay out of scope (design non-goals); the same mechanism can carry them later.

## Impact Analysis

### Technical Impact

- Two new example workspaces. Rule code changes only if a chip-specific gap shows up.
- No new `bazel_dep`. The Zigbee libraries are registry archives pinned by the lock's hashes.

### User Impact

- New capability, no breaking change. A ZC (or ZR) needs an `sdkconfig`, so the source path.

## Implementation Plan

1. `examples/zigbee_ed_esp32c6`: port the esp-zigbee light-bulb end device; prebuilt path.
2. `examples/zigbee_zc_esp32h2`: coordinator app, `sdkconfig.defaults`, `idf_component.yml`,
   `dependencies.lock` written with `update_components`.
3. Per example: ELF machine, image, `esp_zb_init` symbol, QEMU refusal tests.

## Acceptance Criteria

- [ ] The esp32c6 ZED builds on the prebuilt path: e_machine 243, a valid esp32c6 image, `esp_zb_init` defined ([Zigbee](../features/zigbee.md))
- [ ] The esp32h2 ZC builds on the source path with pinned managed Zigbee libraries: e_machine 243, a valid esp32h2 image, `esp_zb_init` defined ([Zigbee](../features/zigbee.md))
- [ ] A QEMU boot test on either firmware fails at analysis and names the chip ([Firmware](../features/firmware.md))
- [ ] Tests passing for all affected features

## References

### Affected Features (Complete List)

- [Zigbee](../features/zigbee.md) — new feature doc
- [Firmware](../features/firmware.md) — chip table: esp32c6, esp32h2 build-only

### Related Documentation

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md) G3, G10
- Changeset: [2026-12-19-esp-idf-n9-zigbee.md](./2026-12-19-esp-idf-n9-zigbee.md)
