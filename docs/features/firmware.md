# Firmware

## Overview

`esp_idf_firmware` builds ESP-IDF firmware for one chip. One rule call produces the application
image, the ELF, the bootloader, the partition table and the flash offsets, and hands them to the
consumer as a single provider. The rule has two build paths behind one API: with a project
`sdkconfig` it runs ESP-IDF's own CMake build (the source path); without one it links natively in
Bazel against Espressif's prebuilt ESP-IDF libraries (the prebuilt path).

## Technical Context

### Problem Statement

Building ESP-IDF firmware outside Bazel means wrapping `idf.py` with a host Python, pip and git:
the build depends on whatever those resolve to on each machine, and Bazel sees only an opaque
success or failure. A consumer of this module could previously build plain C for the chip
platforms, but not run ESP-IDF's own build system or get flashable images.

### Target Consumers

- **Consumer type**: a firmware project that builds ESP-IDF v6.1.1 application code for esp32,
  esp32c3, esp32c6 or esp32h2.
- **Integration point**: `BUILD` — `esp_idf_firmware(name, chip, srcs, sdkconfig, components,
  managed_components, partitions)`; the consumer's
  `MODULE.bazel` already repeats the `rules_foreign_cc` `tools` tags and registers the cc hub and
  the Python toolchain from its root (see [Toolchains](toolchains.md)).

## Requirements

### Core Capabilities

- `esp_idf_firmware(name, chip, srcs, sdkconfig, components, managed_components, partitions)` —
  with `sdkconfig` (a project sdkconfig defaults file) the firmware takes the **source path**:
  ESP-IDF v6.1.1's own CMake build of `srcs` (the project's `main` component), its
  `components` (see [Components](components.md)) and its managed components. The build
  downloads the pinned v6.1.1 release zip once and forces
  `CONFIG_APP_REPRODUCIBLE_BUILD=y` and `CONFIG_IDF_TARGET="<chip>"`.
- An sdkconfig that names a different chip fails the build before CMake runs; the message names
  both the file's target and the rule's chip.
- Without `sdkconfig` the firmware takes the **prebuilt path** — see below.
- Generated targets: `:<name>` (the `.bin` files by default; `EspIdfFirmwareInfo` as the provider)
  and `:<name>.elf`.

### Developer Experience

- Clear attribute names: `name`, `chip`, `srcs`, `sdkconfig`; every error names the offending
  values (unknown chip, sdkconfig/chip mismatch, missing build outputs).
- Minimal working examples: [`examples/hello_esp32`](../../examples/hello_esp32/) (esp32) and
  [`examples/hello_esp32c3`](../../examples/hello_esp32c3/) (esp32c3, plus an esp32 twin in the
  same workspace).

### Hermeticity

- No host git, Python, cmake, ninja or compiler reaches the build: the action's `PATH` is a shim
  directory (a `git` that exits 1, the pinned ninja, the chip compiler's bin directory) plus
  `/usr/bin:/bin`; `PYTHON` is the hermetic `idf_python` launcher.
- The built ELF embeds no path of the machine or sandbox that built it — checked by
  `tests/checks/no_build_paths.sh` against the markers of the Bazel build (`/execroot/`,
  `/sandbox/`, `linux-sandbox`, `bazel-out`, `/tmp/bazel`, `_bazel_` for the output base). The
  check deliberately does not grep `/home/` and `/Users/`: ESP-IDF v6.1.1 ships prebuilt archives
  whose debug info carries the paths of the machines Espressif built them on, and those blobs are
  linked into every firmware.
- The same inputs produce the same `.bin` bytes on a stripped host `PATH`
  (`tests/source_build_stripped_path.sh`), and the CMake action re-runs only when its inputs
  change (`tests/source_build_rebuild_scope.sh`).

## Prebuilt path

Calling `esp_idf_firmware` **without `sdkconfig`** links the app natively in Bazel against
Espressif's prebuilt ESP-IDF v6.1.1 libraries — the arduino-esp32 4.0.0 `<chip>-libs` package of
the selected chip. The path is fast and incremental: the libraries are pre-compiled, so only the
app's own sources are compiled.

- **The libraries**: each `@esp_idf_libs_<chip>` repository is one pinned archive
  (`<chip>-libs-4.0.0.zip`, `sha256` in `esp_idf/extensions.bzl`). Its BUILD file is
  **generated**, not hand-written: the `esp_idf_libs_repo` repository rule reads the package's
  `flags/*` (includes, defines, compiler and linker flags, linker scripts, archive list) and
  writes the `cc_library` named `:idf` plus the `:ld_scripts` target from them.
- **The app**: a `cc_binary` compiled and linked with the chip's hermetic gcc toolchain on
  `//esp_idf/platforms:<chip>`.
- **The bootloader**: the package ships `bin/bootloader_<mode>_<freq>.elf`; the rule picks the
  one the package's `sdkconfig` selects and converts it to its flashable image with
  `esptool elf2image`.
- **The outputs** are the same as the source path's: the ELF, the app `.bin` (esptool
  `elf2image`), the bootloader `.bin`, the partition table `.bin` (`gen_esp32part` over the
  `partitions` CSV the firmware names, or IDF's default single-app table from `@esp_idf_src`
  when none is set), and `flash_args` at the chip's
  `bootloader_offset`, `0x8000` and `0x10000`. Both paths return `EspIdfFirmwareInfo`, so flash,
  monitor and QEMU do not know which path built the firmware.
- **What it cannot do**: no managed components — the rule fails at **analysis** with a message
  that says to add an `sdkconfig` (local components and a custom partition table work; pass an
  `sdkconfig` to take the source path) — and no custom `sdkconfig` (the configuration is the
  package's own).
- **UART logging**: the shipped packages compile INFO logs out (their sdkconfig log levels are
  1), so the prebuilt path's UART shows the app's own ERROR-level lines and nothing from the
  libraries.

```python
# BUILD.bazel
esp_idf_firmware(
    name = "hello_esp32_pre",
    srcs = ["main/hello.c"],
    chip = "esp32",                   # no sdkconfig — the prebuilt path
)
```

## Chips

The chip table (`esp_idf/chips.bzl`) carries one entry per supported chip: the architecture, the
gcc toolchain and tool prefix, the platform constraint, the QEMU machine, the prebuilt libs
package and the bootloader flash offset. The rules read the chip from the `chip` attribute and
drive everything else from the table — the bootloader offset (`0x1000` for esp32, `0x0` for
esp32c3), the QEMU binary and machine (`qemu-system-xtensa -machine esp32` /
`qemu-system-riscv32 -machine esp32c3`), and the image's chip id.

| Chip | Arch | Build | QEMU boot |
|------|------|-------|-----------|
| esp32 | xtensa | ✅ both paths | ✅ both paths |
| esp32c3 | riscv32 | ✅ both paths | ✅ both paths |
| esp32c6 | riscv32 | ✅ prebuilt path (Zigbee ZED) | ❌ no QEMU machine |
| esp32h2 | riscv32 | ✅ source path (Zigbee ZC) | ❌ no QEMU machine |

esp32c6 and esp32h2 are **build-only** chips: Espressif's QEMU has no machine for either, and an
`esp_idf_qemu_test` on such a firmware fails at analysis with a message that names the chip. The
Zigbee roles are their proven paths — see [Zigbee](zigbee.md).

One Bazel invocation may build firmwares for several chips: the source-path action puts only its
chip's compiler `bin/` on `PATH`, and IDF selects the compiler by name — `examples/hello_esp32c3`
builds esp32 and esp32c3 source-path firmwares in one `bazel test //...`, each checked to be the
right architecture (e_machine 94 vs 243).

```python
# BUILD.bazel
esp_idf_firmware(
    name = "hello_esp32c3_src",
    srcs = ["main/hello.c"],
    chip = "esp32c3",                 # the only difference from an esp32 firmware
    sdkconfig = "sdkconfig.defaults",
)
```

## API

### Rule

- `esp_idf_firmware(name, chip, srcs, sdkconfig = None, components = [], managed_components = [], partitions = None, visibility = None, tags = None)`
  - `chip`: a key of `CHIPS` (`esp_idf/chips.bzl`) — esp32, esp32c3, esp32c6, esp32h2.
   140|  - `srcs`: the project's sources, compiled as the `main` component.
  - `sdkconfig`: the project's sdkconfig defaults file; without it the firmware takes the
    prebuilt path.
  - `components`: `esp_idf_component` targets linked on both paths (see
    [Components](components.md)).
  - `managed_components`: `@idf_components//...` targets from a pinned `dependencies.lock` —
    source path only; the prebuilt path refuses them at analysis.
  - `partitions`: a custom partition-table CSV (both paths; the default is IDF's single-app
    table).

### Provider

- `EspIdfFirmwareInfo` — `chip` (str), `elf`, `app_bin`, `bootloader_bin`,
  `partition_table_bin` (Files), `flash_args` (dict: flash offset → the image written there).
  The flash, monitor, QEMU and parity features read only this provider.
- `EspIdfToolchainBundleInfo` — `bin_dir`, `tool_prefix`: the chip compiler, resolved for the
  chip's platform, for an action that runs in the host configuration.

Output groups on `:<name>`: `elf`, `app_bin`, `bootloader_bin`, `partition_table_bin`,
`flash_args_json`.

## Integration Example

```python
# BUILD.bazel
load("@bazel_esp_idf//esp_idf:defs.bzl", "esp_idf_firmware")

esp_idf_firmware(
    name = "hello_esp32_src",
    srcs = ["main/hello.c"],
    chip = "esp32",
    sdkconfig = "sdkconfig.defaults",
)
```

The consumer `MODULE.bazel` setup is the one in [`README.md`](../../README.md#consumer-setup)
(the `tools` tags, the cc hub, the Python toolchain) — nothing extra for firmware.

## Acceptance Criteria

### Functional

- ✅ `examples/hello_esp32:hello_esp32_src` builds an esp32 ELF (e_machine 94) with a valid app
  image (magic, segments, checksum, sha256).
- ✅ The default single-app partition table has 3 entries; flash offsets 0x1000, 0x8000, 0x10000.
- ✅ An sdkconfig naming another chip fails with both names in the message; a match passes.
- ✅ The action re-runs only when its inputs change.
- ✅ `examples/hello_esp32:hello_esp32_pre` (no `sdkconfig`) builds an esp32 ELF (e_machine 94)
  linked against the prebuilt libs; the image is a valid esp32 app image; the ELF defines
  `app_main`, `call_start_cpu0` and `esp_log` (the IDF 6 API).
- ✅ `hello_esp32_pre` boots in QEMU; the libs BUILD files are generated from the packages'
  `flags/*` (unit-tested by `//esp_idf/tests:libs_build_test`).
- ✅ `examples/hello_esp32c3:hello_esp32c3_src` and `:hello_esp32c3_pre` (esp32c3, riscv32) build
  on both paths — e_machine 243 ELFs, valid esp32c3 app images — and both boot in QEMU
  (`qemu-system-riscv32 -machine esp32c3`).
- ✅ The same workspace builds an esp32 firmware in the same `bazel test //...`; each chip's ELF
  has its own architecture (esp32 e_machine 94, esp32c3 e_machine 243).
- ✅ `examples/zigbee_ed_esp32c6` (esp32c6, prebuilt path) and
  `examples/zigbee_zc_esp32h2` (esp32h2, source path) build Zigbee firmwares — e_machine 243
  ELFs, valid chip images, the Zigbee entry symbol linked (see [Zigbee](zigbee.md)).
- ✅ An `esp_idf_qemu_test` on an esp32c6 or esp32h2 firmware fails at analysis and names the
  chip.

### Hermeticity

- ✅ The ELF embeds no build path (execroot, sandbox, bazel-out, the `_bazel_` output base).
- ✅ The same `.bin` bytes with a stripped host `PATH` (`PATH=/usr/bin:/bin`, git moved away).

## Related Documentation

- [Zigbee](zigbee.md) — the Zigbee end device and coordinator on the build-only chips.
- [Architecture](../architecture.md) — the two build paths: the source build's five stages, the
  generated prebuilt libs, and the build action's environment.
- [Components](components.md) — `esp_idf_component`, managed components and the lock refresh.
- [Toolchains](toolchains.md) — the chip compilers both paths use.
