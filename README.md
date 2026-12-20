# bazel_esp_idf

Hermetic Bazel rules for [ESP-IDF](https://github.com/espressif/esp-idf) firmware, built on the
C/C++ toolchains of [`bazel_cc_hermetic`](https://github.com/mantasindrasius/bazel-cc-hermetic).

**Status: the module builds.** The root module (`bazel_esp_idf` 0.0.0) builds and tests green with
`bazel build //... && bazel test //...`; the ESP-IDF rules themselves land across the `#esp-idf`
PR stack. CI runs the root module and every example on **Linux x86_64 and Linux arm64**, proves
the builds hermetic (no host paths in any output, no host tools needed) and checks the source
path's output **byte-identical** to the same project built by `idf.py` in Espressif's
`espressif/idf:v6.1.1` container. macOS arm64 is not yet supported for the QEMU/source-path CI
leg — the shim work and the open blocker are tracked in
`docs/todo/2026-12-20-esp-idf-macos-arm64-qemu-source-build.md`. The design is in
[`docs/superpowers/specs/2026-12-19-bazel-esp-idf-design.md`](docs/superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
and the plan in
[`docs/superpowers/plans/2026-12-19-bazel-esp-idf-plan.md`](docs/superpowers/plans/2026-12-19-bazel-esp-idf-plan.md);
the repository layout is in [`docs/architecture.md`](docs/architecture.md).

## What the module provides

The module declares, in its own `MODULE.bazel`:

- the **Espressif gcc chip toolchains** for esp32, esp32c3, esp32c6 and esp32h2
  (crosstool-NG `esp-15.2.0_20251204`, the ESP-IDF v6.1.1 toolchain; every archive pinned with
  `sha256`), registered for you — a consumer writes **no `cc` tags**;
- one **platform per chip**: `@bazel_esp_idf//esp_idf/platforms:<chip>`;
- the **zig 0.17.1 host toolchains** for Linux x86_64, Linux aarch64 and macOS aarch64;
- a **hermetic Python 3.12** with the IDF v6.1.1 requirements, one fully hashed lock per host,
  and the `@bazel_esp_idf//esp_idf/private:idf_python` launcher every IDF Python tool runs
  through;
- the pinned **CMake 4.0.7 and ninja 1.12.1** of the source-path build (via `rules_foreign_cc`); and
- the **`esp_idf_firmware` rule**, with two build paths behind one API: with a project
  `sdkconfig` it runs ESP-IDF v6.1.1's own CMake build of your sources; without one it links
  natively against Espressif's prebuilt ESP-IDF v6.1.1 libraries (arduino-esp32 4.0.0). Either
  way it produces the app `.bin`, the ELF, the bootloader, the partition table and the flash
  offsets — no host git, Python, cmake, ninja or compiler; and
- the **`esp_idf_qemu_test` rule**, which boots a firmware in Espressif's QEMU — built from source
  with hermetic dependencies, no host library — and passes when the expected UART lines appear in
  order; and
- the **`bazel run` flash and monitor targets** every `esp_idf_firmware` gets: `<name>.flash`
  writes the firmware to a board with the hermetic esptool, `<name>.monitor` opens the serial
  monitor with the hermetic esp-idf-monitor — both through `//esp_idf/private:idf_python`, no host
  Python or tool installed; and
- **components**: the **`esp_idf_component` rule** for your own components (both build paths),
  and **managed components** from the IDF Component Registry pinned by a `dependencies.lock`
  through the `esp_idf.components` module-extension tag (source path only; refreshed with
  `bazel run @bazel_esp_idf//esp_idf:update_components`), plus a custom `partitions` CSV on
  `esp_idf_firmware`.

```sh
bazel run //:app.flash -- -p /dev/ttyUSB0     # write the firmware to the board
bazel run //:app.flash -- --dry-run           # print the esptool command, run nothing
bazel run //:app.monitor -- -p /dev/ttyUSB0   # open the serial monitor
```

Feature docs: [`docs/features/toolchains.md`](docs/features/toolchains.md),
[`docs/features/firmware.md`](docs/features/firmware.md),
[`docs/features/components.md`](docs/features/components.md),
[`docs/features/zigbee.md`](docs/features/zigbee.md),
[`docs/features/qemu-tests.md`](docs/features/qemu-tests.md),
[`docs/features/flash-and-monitor.md`](docs/features/flash-and-monitor.md).

## Consumer setup

```python
# MODULE.bazel
bazel_dep(name = "bazel_esp_idf", version = "0.0.0")

# bazel_cc_hermetic is not in a registry and an override only works in the root module, so a
# consumer repeats it:
bazel_dep(name = "bazel_cc_hermetic", version = "0.0.0")
git_override(
    module_name = "bazel_cc_hermetic",
    commit = "b7d08c050f69ff80b3ee66dc7b5e1ef5fdaa93e2",
    remote = "https://github.com/mantasindrasius/bazel-cc-hermetic.git",
)

# The chip toolchains are registered by bazel_esp_idf — no cc tags of your own.

# bazel_esp_idf's rules_foreign_cc tools tags do not reach a consumer (a non-root tools tag
# never registers a toolchain), so the consumer repeats them; the root's tags suppress the
# rules_foreign_cc defaults:
tools = use_extension("@rules_foreign_cc//foreign_cc:extensions.bzl", "tools")
tools.cmake(mode = "binary", version = "4.0.7")
tools.ninja(mode = "binary", version = "1.12.1")
tools.make(mode = "noop")
tools.m4(mode = "noop")
tools.pkgconfig(mode = "noop")

# For host/exec builds, register bazel_esp_idf's hub toolchains from the root, so these
# registrations precede rules_cc's autoconf fallback (which cannot build without a host
# compiler):
cc = use_extension("@bazel_cc_hermetic//cc:extensions.bzl", "cc")
use_repo(cc, "cc_toolchains")
register_toolchains("@cc_toolchains//:all")
```

Then select a chip with its platform, e.g. in a `BUILD` file:

```python
platform_binary(
    name = "hello_esp32",
    platform = "@bazel_esp_idf//esp_idf/platforms:esp32",
    ...
)
```

And build ESP-IDF firmware with its own CMake build:

```python
# BUILD.bazel
load("@bazel_esp_idf//esp_idf:defs.bzl", "esp_idf_firmware")

esp_idf_firmware(
    name = "hello_esp32_src",
    srcs = ["main/hello.c"],          # your "main" component
    chip = "esp32",
    sdkconfig = "sdkconfig.defaults", # a project sdkconfig defaults file
)

# :hello_esp32_src          the .bin files (app, bootloader, partition table)
# :hello_esp32_src.elf      the application ELF
```

Without the `sdkconfig` attribute the firmware takes the prebuilt path: the app is linked
natively against Espressif's prebuilt ESP-IDF v6.1.1 libraries of the chip
(arduino-esp32 4.0.0), fast and incremental — same outputs, same provider:

```python
# BUILD.bazel
esp_idf_firmware(
    name = "hello_esp32_pre",
    srcs = ["main/hello.c"],
    chip = "esp32",                   # no sdkconfig — the prebuilt path
)
```

The prebuilt path cannot take a custom `sdkconfig` (the configuration is the package's own) and
refuses managed components at analysis — pass an `sdkconfig` for the source path.

Add your own components and registry components (and a custom partition table) with
`esp_idf_component` and the `esp_idf_firmware` `components` / `managed_components` /
`partitions` attributes:

```python
# MODULE.bazel — pin registry components (refresh the lock with
# bazel run @bazel_esp_idf//esp_idf:update_components -- $PWD/main)
esp_idf = use_extension("@bazel_esp_idf//esp_idf:extensions.bzl", "esp_idf")
esp_idf.components(
    lock = "//:dependencies.lock",
    manifest = "//:main/idf_component.yml",
    sha256s = {"espressif/led_strip": "…"},   # each locked archive's sha256
)
use_repo(esp_idf, "idf_components")
```

```python
# BUILD.bazel
load("@bazel_esp_idf//esp_idf:defs.bzl", "esp_idf_component", "esp_idf_firmware")

esp_idf_component(
    name = "blink_led",
    srcs = ["blink_led.c"],
    hdrs = ["include/blink_led.h"],
    includes = ["include"],
    requires = ["driver"],
)

esp_idf_firmware(
    name = "app",
    srcs = ["main/main.c"],
    chip = "esp32",
    sdkconfig = "sdkconfig.defaults",
    components = ["//components/blink_led"],              # local component — both paths
    managed_components = ["@idf_components//espressif__led_strip"],  # registry — source path only
    partitions = "partitions.csv",                        # custom partition table — both paths
)
```

And prove it boots, with a QEMU boot test:

```python
# BUILD.bazel
load("@bazel_esp_idf//esp_idf:defs.bzl", "esp_idf_qemu_test")

esp_idf_qemu_test(
    name = "boot_test",
    expect = [                       # UART lines, in order
        "ESP-IDF v6.1.1 2nd stage bootloader",
        "Calling app_main()",
        "Hello from bazel_esp_idf",
    ],
    firmware = ":hello_esp32_src",   # any esp_idf_firmware target
)
```

The working consumer is [`examples/toolchains`](examples/toolchains/): a plain-C `cc_binary` (no
IDF) linked for each of the four chip platforms, checked through ELF-machine tests. The working
firmware examples are [`examples/hello_esp32`](examples/hello_esp32/) and
[`examples/hello_esp32c3`](examples/hello_esp32c3/): one `main/hello.c` built two ways — the
source path (`:<name>_src`) and the prebuilt path (`:<name>_pre`) — with byte-level checks and a
QEMU boot test for each. [`examples/components`](examples/components/) adds a local component on
both paths, the managed `espressif/led_strip` on the source path and a custom `partitions.csv`,
with a QEMU boot test on esp32. [`examples/zigbee_ed_esp32c6`](examples/zigbee_ed_esp32c6/) is a
Zigbee end device on the prebuilt path and [`examples/zigbee_zc_esp32h2`](examples/zigbee_zc_esp32h2/)
a Zigbee coordinator on the source path with two pinned managed libraries — both build-only,
since QEMU has no machine for these chips (see
[`docs/features/zigbee.md`](docs/features/zigbee.md)). The supported chips:

| Chip | Arch | Build | QEMU boot |
|------|------|-------|-----------|
| esp32 | xtensa | ✅ both paths | ✅ both paths |
| esp32c3 | riscv32 | ✅ both paths | ✅ both paths |
| esp32c6 | riscv32 | ✅ prebuilt path (Zigbee ZED) | ❌ no QEMU machine |
| esp32h2 | riscv32 | ✅ source path (Zigbee ZC) | ❌ no QEMU machine |

One Bazel invocation may build firmwares for several chips; each build uses only its own chip's
compiler (`examples/hello_esp32c3` builds esp32 and esp32c3 in one `bazel test //...`).

## Examples

Run an example with:

```sh
tests/run_examples.sh <example>
```
