# Components

## Overview

Real ESP-IDF firmware is more than one `main` component. This module supports two kinds beyond
the firmware's own sources, on top of `esp_idf_firmware`:

- **Local components** — the `esp_idf_component` rule: your own C/C++ components, usable on
  both build paths (the source path renders them as IDF component directories, the prebuilt
  path links them as `cc_library` archives).
- **Managed components** — components from the [IDF Component Registry](https://components.espressif.com/),
  pinned by a `dependencies.lock` and downloaded once by a Bazel module extension, never by a
  build action. They work on the **source path only**.

Both paths also take a custom **partition table** (`partitions` attribute of
`esp_idf_firmware`, documented in [Firmware](firmware.md)).

## Technical Context

### Problem Statement

The reference setup lets `idf.py` download registry components at build time and registers
local components through CMake. In this module a build action never downloads
(`IDF_COMPONENT_MANAGER=0` is forced), so registry components must be fetched and pinned ahead
of the build — and the prebuilt path has no CMake, so there is no `idf_component_register` to
translate.

### Target Consumers

- **Consumer type**: a firmware project with more than one source directory, or with a
  dependency from the IDF Component Registry.
- **Integration point**: `BUILD` — `esp_idf_component(...)` and the `components` /
  `managed_components` attributes of `esp_idf_firmware`; `MODULE.bazel` — the
  `esp_idf.components` tag.

## Requirements

### Core Capabilities

- **`esp_idf_component(name, srcs, hdrs, includes, requires, priv_requires, deps)`** — a local
  component. `requires` / `priv_requires` are IDF component names (they become
  `REQUIRES` / `PRIV_REQUIRES` on the source path); `deps` are other `esp_idf_component`
  targets (they become the component's own directory dependencies). `includes` are public
  include directories relative to the component's package (`includes = ["include"]` for
  headers under `include/`).
- **Both build paths** — on the source path each component becomes `components/<name>/` with a
  generated `CMakeLists.txt` that calls `idf_component_register`; on the prebuilt path the
  firmware's `cc_binary` compiles the component's sources with the libs package's response
  files and links its headers through a header-only `cc_library`. A component's transitive
  `deps` are ordered deps-first in both renderings.
- **`esp_idf.components(manifest, lock, sha256s)`** — a module-extension tag. It parses
  `dependencies.lock` (never resolving a version — the lock is the resolution) and creates one
  repository per locked registry component, exposed through the `@idf_components` hub as
  `@idf_components//<namespace>__<name>`. Every download is pinned: the repository rule
  cross-checks the registry's API record for the locked version against the lock's
  `component_hash`, and the archive bytes are pinned by the tag's `sha256s` (the lock's
  `component_hash` is the Component Manager's *directory* hash, which Bazel's downloader
  cannot recompute). A locked component with no recorded `sha256` fails with a message naming
  it — nothing is ever silently downloaded.
- **`esp_idf_firmware(components = [...], managed_components = [...], partitions = "...")`** —
  `components` take `esp_idf_component` labels (both paths); `managed_components` take
  `@idf_components//...` labels (source path only); `partitions` is a partition-table CSV
  (both paths).
- **The refusal**: a firmware **without** `sdkconfig` (the prebuilt path) that names
  `managed_components` fails at **analysis** with a message that says to add an `sdkconfig` —
  never a silently ignored attribute.
- **Lock refresh**: `bazel run @bazel_esp_idf//esp_idf:update_components -- <manifest dir>`
  runs the hermetic IDF Component Manager and rewrites `dependencies.lock` next to the
  manifest's project. It is a developer command — the one place that reaches the registry,
  never a build action, never run in CI.

### Hermeticity

- A build action never downloads: the component repositories are fetched by Bazel itself,
  pinned by `sha256` (the registry archive) and the lock's `component_hash` (the files); the
  CMake build runs with `IDF_COMPONENT_MANAGER=0`.
- The lock parser is a pure function of the lock text — the build is a pure function of the
  lock file, unit-tested against a fixture (`//esp_idf/tests:components_lock_test`).
- `update_components` runs only through `bazel run` with the hermetic `idf_python` launcher and
  its `idf_pip` packages — no host Python, no host pip.

## What a consumer writes

```python
# MODULE.bazel — pin the registry components (after refreshing the lock once)
esp_idf = use_extension("@bazel_esp_idf//esp_idf:extensions.bzl", "esp_idf")
esp_idf.components(
    lock = "//:dependencies.lock",
    manifest = "//:main/idf_component.yml",
    sha256s = {"espressif/led_strip": "47dc5e64…"},  # each locked archive's sha256
)
use_repo(esp_idf, "idf_components")
```

```python
# components/blink_led/BUILD.bazel
load("@bazel_esp_idf//esp_idf:defs.bzl", "esp_idf_component")

esp_idf_component(
    name = "blink_led",
    srcs = ["blink_led.c"],
    hdrs = ["include/blink_led.h"],
    includes = ["include"],
    requires = ["driver"],
)
```

```python
# BUILD.bazel
load("@bazel_esp_idf//esp_idf:defs.bzl", "esp_idf_firmware")

# Source path: local component + managed component + custom partition table
esp_idf_firmware(
    name = "app",
    srcs = ["main/main.c"],
    chip = "esp32",
    sdkconfig = "sdkconfig.defaults",
    components = ["//components/blink_led"],
    managed_components = ["@idf_components//espressif__led_strip"],
    partitions = "partitions.csv",
)

# Prebuilt path: the same local component and partition table; no managed components
esp_idf_firmware(
    name = "app_pre",
    srcs = ["main/main.c"],
    chip = "esp32",
    components = ["//components/blink_led"],
    partitions = "partitions.csv",
)
```

```sh
bazel run @bazel_esp_idf//esp_idf:update_components -- $PWD/main   # refresh dependencies.lock
```

The working example is [`examples/components`](../../examples/components/): a local `blink_led`
component on both paths, the managed `espressif/led_strip` 3.1.1 on the source path, a custom
`partitions.csv` with a 2 MB factory app, and five tests including a QEMU boot on esp32.

## API

### Rules

- `esp_idf_component(name, srcs = [], hdrs = [], includes = [], requires = [], priv_requires = [], deps = [], visibility = None, tags = None)`
  (exported from `@bazel_esp_idf//esp_idf:defs.bzl`).

### Attributes of `esp_idf_firmware`

- `components`: labels of `esp_idf_component` targets — both build paths.
- `managed_components`: labels from the `@idf_components` hub — source path only; the prebuilt
  path refuses them at analysis.
- `partitions`: a partition-table CSV — both paths; see [Firmware](firmware.md).

### Provider

- `EspIdfComponentInfo` — `name`, `srcs`, `hdrs`, `includes`, `requires`, `priv_requires`,
  `deps`, `package`. Read by both build paths; never consumed directly by a firmware.

### Module-extension tag

- `esp_idf.components(manifest, lock, sha256s = {})` → the hub `@idf_components`, one
  `//<namespace>__<name>` target per locked registry component. Only registry components
  (`source.type: service`) are supported in a lock; a git or path source fails with a clear
  message.

## What CI proves and what it does not

CI builds and boots the example on both paths, decodes the custom partition table and asserts
the managed component's symbol in the source ELF. CI never runs `update_components` (it needs
network and the registry) and never proves the prebuilt path's *refusal* beyond the root
analysis test `//esp_idf/tests:managed_components_need_sdkconfig_test`, which does.

## Acceptance Criteria

### Functional

- ✅ A local component with `requires = ["driver"]` builds and links on both paths
  (`blink_led_init` defined in both ELFs of `examples/components`).
- ✅ `espressif/led_strip`, pinned in `dependencies.lock`, builds on the source path with no
  download in any build action (`led_strip_new_rmt_device` defined in the source ELF).
- ✅ Managed components without `sdkconfig` fail at analysis with `add an sdkconfig`
  (`//esp_idf/tests:managed_components_need_sdkconfig_test`).
- ✅ The lock parser returns one entry per registry component — name, version, registry URL,
  hash — skips the `idf` pseudo-dependency, and fails on a missing hash or a non-registry
  source (`//esp_idf/tests:components_lock_test`).
- ✅ A custom `partitions.csv` with a 2 MB factory app is used on both paths and decodes
  correctly (`partition_table_test`: `factory` app at `0x10000`, size `0x200000`).
- ✅ The example firmware boots on esp32 in QEMU (`boot_test`).

## Dependencies

- [Firmware](firmware.md) — `esp_idf_firmware` carries the components and the partition table.
- [Toolchains](toolchains.md) — the chip compilers the components are compiled with.

## Related Documentation

- [Architecture](../architecture.md) — how components reach each build path.
- [Firmware](firmware.md) — the two build paths and the `partitions` attribute.
