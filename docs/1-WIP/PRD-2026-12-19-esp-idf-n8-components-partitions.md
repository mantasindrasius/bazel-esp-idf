# Components, managed components and partition tables - PRD

**Date**: 2026-12-19
**PRD Type**: Enhancement

## Affected Features

- **Primary Feature**: [Components](../features/components.md) (new) — `esp_idf_component` and
  managed components from the IDF Component Registry
- **Related Feature**: [Firmware](../features/firmware.md) — `esp_idf_firmware` gains the
  `components`, `managed_components` and `partitions` attributes

## Summary

A firmware can use its own components and pinned registry components, and can have a custom
partition table. User components and partition tables work on both build paths. Registry
components work on the source path only.

## Background

Real ESP-IDF projects are more than one `main` component. The reference wrapper
(`@wix/maker-esp-idf`) has `espIdfComponent` and lets `idf.py` download registry components at
build time. In this module a build never downloads, so registry components must be pinned ahead
of the build. A custom `partitions.csv` is needed for apps larger than the default 1 MB factory
partition, and for OTA layouts.

## Proposed Changes

### What's Changing

- **New rule `esp_idf_component`** (`@bazel_esp_idf//esp_idf:defs.bzl`):
  `esp_idf_component(name, srcs, hdrs, includes, requires, priv_requires, deps)`.
  `requires` / `priv_requires` are IDF component names. `deps` are other `esp_idf_component`
  targets. It works on both paths.
- **`esp_idf_firmware` attributes**: `components` (list of `esp_idf_component`),
  `managed_components` (labels from `@idf_components`), `partitions` (a CSV file).
- **New extension tag**: `esp_idf.components(manifest = "//main:idf_component.yml", lock = "//:dependencies.lock")`
  and `use_repo(esp_idf, "idf_components")`. Each locked component becomes a pinned repo.
- **Lock refresh**: `bazel run @bazel_esp_idf//esp_idf:update_components` runs the hermetic IDF
  Component Manager and rewrites `dependencies.lock`.
- **Clear refusal**: a firmware without `sdkconfig` that names `managed_components` fails at
  analysis. The message says to add an `sdkconfig`.

### What's Staying the Same

- A firmware that uses none of the new attributes builds exactly as before, on both paths.
- Build actions never download; `IDF_COMPONENT_MANAGER=0` stays.
- `EspIdfFirmwareInfo` keeps its fields; a custom table still flashes at `0x8000`.

## Impact Analysis

### Technical Impact

- New `esp_idf/private/component.bzl`, `components_lock.bzl`, `update_components.sh`; changes to
  `project.bzl`, `prebuilt_build.bzl`, `source_build.bzl`, `extensions.bzl`, `defs.bzl`.
- No new `bazel_dep`. Registry archives are pinned by the lock's hashes.
- New example workspace `examples/components`.

### User Impact

- New public rule and attributes; no breaking change.
- A consumer that wants registry components adds the `esp_idf.components` tag and a
  `dependencies.lock` (written by `update_components`), and sets an `sdkconfig` on the firmware.

## Implementation Plan

1. `esp_idf_component` + provider; components on the prebuilt path (`cc_library`) and on the
   source path (generated `idf_component_register`).
2. Lock parser (pure function, unit test), extension tag, `@idf_components` hub.
3. `managed_components` on the source path; the analysis refusal on the prebuilt path (Review
   Focus 5).
4. `partitions` on both paths.
5. `update_components` run target.
6. `examples/components` with 5 tests, including a QEMU boot on esp32.

## Acceptance Criteria

- [ ] A local component with `requires = ["driver"]` builds and links on both paths ([Components](../features/components.md))
- [ ] `espressif/led_strip`, pinned in `dependencies.lock`, builds on the source path with no download in any build action ([Components](../features/components.md))
- [ ] Managed components without `sdkconfig` fail at analysis with `add an sdkconfig` ([Components](../features/components.md))
- [ ] A custom `partitions.csv` with a 2 MB factory app is used on both paths and decodes correctly ([Firmware](../features/firmware.md))
- [ ] The example firmware boots on esp32 in QEMU
- [ ] Tests passing for all affected features

## References

### Affected Features (Complete List)

- [Components](../features/components.md) — new feature doc
- [Firmware](../features/firmware.md) — three new `esp_idf_firmware` attributes

### Related Documentation

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md) §6, G8, G9
- Changeset: [2026-12-19-esp-idf-n8-components-partitions.md](./2026-12-19-esp-idf-n8-components-partitions.md)
