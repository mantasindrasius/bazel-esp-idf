# Zigbee

## Overview

`esp_idf_firmware` builds ESP Zigbee firmware for the two 802.15.4 chips: an **end device (ZED)**
on esp32c6 through the prebuilt path and a **coordinator (ZC)** on esp32h2 through the source
path. The Zigbee stack comes from the chip's libraries — shipped inside the prebuilt libs
package, or pinned as managed components on the source path. Both roles are build-only:
Espressif's QEMU has no machine for either chip, and an `esp_idf_qemu_test` on such a firmware
fails at analysis with a message that names the chip.

## Technical Context

### Problem Statement

The ESP Zigbee SDK needs the 802.15.4 radio, which esp32c6 and esp32h2 have. Without this
feature a consumer of the module could build plain and ESP-IDF firmware for those chips' tool
chains but had no example of linking the Zigbee stack — the prebuilt libs package ships it as
variant archives no `-l` name covers, and a coordinator needs its own `sdkconfig` plus registry
libraries that a build action must never download.

### Target Consumers

- **Consumer type**: a firmware project building a Zigbee end device or coordinator with
  ESP-IDF v6.1.1 on esp32c6 or esp32h2.
- **Integration point**: `BUILD` — the existing
  `esp_idf_firmware(name, chip, srcs, sdkconfig, managed_components, partitions)` attributes;
  on the source path the consumer's `MODULE.bazel` adds the `esp_idf.components` tag (see
  [Components](components.md)). No Zigbee-specific rule or attribute exists.

## Requirements

### Core Capabilities

- **End device (ZED) on esp32c6, prebuilt path**: `esp_idf_firmware` with `chip = "esp32c6"` and
  no `sdkconfig`. The `esp32c6-libs-4.0.0` package ships `CONFIG_ZB_ENABLED=y`,
  `CONFIG_ZB_ZED=y` and the esp-zigbee libraries, so the firmware links the stack from the
  package's archives. The package serves the modern `esp_zigbee.h` API (esp-zigbee-lib 2.x):
  `esp_zigbee_init`, `esp_zigbee_start`, `esp_zigbee_launch_mainloop`. The classic `esp_zb_*`
  compat layer is not reachable on this path — its `CONFIG_ZB_SDK_1xx` gate is not part of the
  package's fixed include flags and defines.
- **Coordinator (ZC) on esp32h2, source path**: `esp_idf_firmware` with `chip = "esp32h2"`, a
  project `sdkconfig.defaults` with `CONFIG_ZB_ENABLED=y`, `CONFIG_ZB_ZCZR=y` and
  `CONFIG_ZB_SDK_1xx=y` — the Kconfig option that switches the classic `esp_zb_*` API on — and
  the managed `espressif/esp-zigbee-lib` 2.1.1 and `espressif/esp-zboss-lib` 1.6.9 pinned in
  `dependencies.lock` (written with `bazel run @bazel_esp_idf//esp_idf:update_components`).
  The coordinator uses a custom `partitions.csv` with the `zb_storage` and `zb_fct` partitions
  the Zigbee stack needs.
- **Build-only is explicit**: `esp_idf_qemu_test` on either firmware fails at **analysis** with a
  message that names the chip (`qemu_machine = None` in `CHIPS` for esp32c6 and esp32h2) — a
  boot test cannot be silently skipped on these chips.

### Developer Experience

- Clear role split: an end device needs no `sdkconfig` (the libs package fixes the role to ZED);
  a coordinator needs its own `sdkconfig`, which means the source path.
- Minimal working examples: [`examples/zigbee_ed_esp32c6`](../../examples/zigbee_ed_esp32c6/)
  (ZED, prebuilt path) and [`examples/zigbee_zc_esp32h2`](../../examples/zigbee_zc_esp32h2/)
  (ZC, source path with pinned managed components), each with four tests: ELF machine
  (e_machine 243), a valid chip image, the Zigbee entry symbol in `.symtab`, and the QEMU
  refusal at analysis.

### Hermeticity

- The Zigbee libraries are never downloaded by a build action: the prebuilt stack comes from the
  pinned `esp32c6-libs-4.0.0.zip` (`sha256` in `esp_idf/extensions.bzl`), the coordinator's
  libraries from registry archives pinned twice — the lock's `component_hash` and the archive
  `sha256` the `esp_idf.components` tag records (see [Components](components.md)).
- No host Zigbee tool exists or is needed: the stack is linked as prebuilt archives with the
  chip's hermetic gcc toolchain.

## API

No new rule surface. The two roles use the existing `esp_idf_firmware` attributes; the Zigbee
sdkconfig options (`CONFIG_ZB_ENABLED`, `CONFIG_ZB_ZED`, `CONFIG_ZB_ZCZR`, `CONFIG_ZB_SDK_1xx`)
are the project's own `sdkconfig` contents on the source path and the libs package's fixed data
on the prebuilt path.

## Integration Example

```python
# BUILD.bazel — Zigbee end device (esp32c6, prebuilt path)
load("@bazel_esp_idf//esp_idf:defs.bzl", "esp_idf_firmware")

esp_idf_firmware(
    name = "zigbee_ed",
    srcs = ["main/zigbee_ed.c"],
    chip = "esp32c6",                 # no sdkconfig — the prebuilt path
)
```

```python
# BUILD.bazel — Zigbee coordinator (esp32h2, source path)
esp_idf_firmware(
    name = "zigbee_zc",
    srcs = ["main/zigbee_zc.c"],
    chip = "esp32h2",
    sdkconfig = "sdkconfig.defaults", # CONFIG_ZB_ENABLED, CONFIG_ZB_ZCZR, CONFIG_ZB_SDK_1xx
    managed_components = [
        "@idf_components//espressif__esp-zigbee-lib",
        "@idf_components//espressif__esp-zboss-lib",
    ],
    partitions = "partitions.csv",    # zb_storage and zb_fct partitions
)
```

The consumer `MODULE.bazel` setup is the one in [`README.md`](../../README.md#consumer-setup);
the coordinator adds the `esp_idf.components` tag with the two libraries' `sha256s`.

## Acceptance Criteria

### Functional

- ✅ `examples/zigbee_ed_esp32c6` builds a Zigbee ZED on the prebuilt path: e_machine 243 ELF, a
  valid esp32c6 app image, `esp_zigbee_init` and `app_main` in `.symtab`.
- ✅ `examples/zigbee_zc_esp32h2` builds a Zigbee ZC on the source path with the two pinned
  managed libraries: e_machine 243 ELF, a valid esp32h2 app image, `esp_zb_init` (the classic
  API, enabled by `CONFIG_ZB_SDK_1xx=y`) and `app_main` in `.symtab`.
- ✅ An `esp_idf_qemu_test` on either firmware fails at analysis with a message that names the
  chip (`esp32c6` / `esp32h2`).

### Hermeticity

- ✅ The coordinator's registry archives are pinned by `dependencies.lock` plus the tag's
  `sha256`s; no build action reaches the registry or the network.

## Related Documentation

- [Firmware](firmware.md) — the two build paths and the chip table (esp32c6 and esp32h2 build
  only, no QEMU machine).
- [Components](components.md) — `esp_idf_component`, managed components and the lock refresh the
  coordinator's libraries come through.
- [QEMU tests](qemu-tests.md) — why a chip with `qemu_machine = None` refuses a boot test at
  analysis.
- [Architecture](../architecture.md) — the generated prebuilt libs link group that carries the
  Zigbee variant archives.
