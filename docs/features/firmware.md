# Firmware

## Overview

`esp_idf_firmware` builds ESP-IDF firmware for one chip with ESP-IDF's own CMake build, inside
Bazel and with no host tools. One rule call produces the application image, the ELF, the
bootloader, the partition table and the flash offsets, and hands them to the consumer as a single
provider.

## Technical Context

### Problem Statement

Building ESP-IDF firmware outside Bazel means wrapping `idf.py` with a host Python, pip and git:
the build depends on whatever those resolve to on each machine, and Bazel sees only an opaque
success or failure. A consumer of this module could previously build plain C for the chip
platforms, but not run ESP-IDF's own build system or get flashable images.

### Target Consumers

- **Consumer type**: a firmware project that builds ESP-IDF v6.1.1 application code for esp32,
  esp32c3, esp32c6 or esp32h2.
- **Integration point**: `BUILD` — `esp_idf_firmware(name, chip, srcs, sdkconfig)`; the consumer's
  `MODULE.bazel` already repeats the `rules_foreign_cc` `tools` tags and registers the cc hub and
  the Python toolchain from its root (see [Toolchains](toolchains.md)).

## Requirements

### Core Capabilities

- `esp_idf_firmware(name, chip, srcs, sdkconfig)` — with `sdkconfig` (a project sdkconfig defaults
  file) the firmware takes the **source path**: ESP-IDF v6.1.1's own CMake build of `srcs` (the
  project's `main` component). The build downloads the pinned v6.1.1 release zip once and forces
  `CONFIG_APP_REPRODUCIBLE_BUILD=y` and `CONFIG_IDF_TARGET="<chip>"`.
- An sdkconfig that names a different chip fails the build before CMake runs; the message names
  both the file's target and the rule's chip.
- Without `sdkconfig` the rule fails at analysis with a message that says the prebuilt path is not
  available yet.
- Generated targets: `:<name>` (the `.bin` files by default; `EspIdfFirmwareInfo` as the provider)
  and `:<name>.elf`.

### Developer Experience

- Clear attribute names: `name`, `chip`, `srcs`, `sdkconfig`; every error names the offending
  values (unknown chip, sdkconfig/chip mismatch, missing build outputs).
- A minimal working example: [`examples/hello_esp32`](../../examples/hello_esp32/).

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

## API

### Rule

- `esp_idf_firmware(name, chip, srcs, sdkconfig = None, visibility = None, tags = None)`
  - `chip`: a key of `CHIPS` (`esp_idf/chips.bzl`) — esp32, esp32c3, esp32c6, esp32h2.
  - `srcs`: the project's sources, compiled as the `main` component.
  - `sdkconfig`: the project's sdkconfig defaults file; required for the source path.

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

### Hermeticity

- ✅ The ELF embeds no build path (execroot, sandbox, bazel-out, the `_bazel_` output base).
- ✅ The same `.bin` bytes with a stripped host `PATH` (`PATH=/usr/bin:/bin`, git moved away).

## Related Documentation

- [Architecture](../architecture.md) — the source path's five stages and the build action's
  environment.
- [Toolchains](toolchains.md) — the chip compilers the source build uses.
