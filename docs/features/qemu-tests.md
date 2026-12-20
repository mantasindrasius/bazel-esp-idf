# QEMU tests

## Overview

`esp_idf_qemu_test` boots a firmware in Espressif's QEMU fork and passes when the expected UART
lines appear, in order. QEMU is built from source inside Bazel with hermetic dependencies, so a
boot test proves on every host what it proves on the developer's machine — no prebuilt emulator
and no host library.

## Technical Context

### Problem Statement

The design's G12 gate — PR checks must prove the firmware boots — needs an emulator. Espressif's
prebuilt QEMU binary loads 14+ host shared libraries (SDL2, slirp, pulseaudio, sndfile, FLAC,
vorbis, …), which pins the CI hosts to whatever those libraries happen to be. The module instead
builds the Espressif QEMU fork from its pinned source on the zig host toolchain, with every
dependency built from a pinned source archive too.

### Target Consumers

- **Consumer type**: a firmware project that wants CI proof its image boots.
- **Integration point**: `BUILD` — `esp_idf_qemu_test(name, firmware, expect, timeout_s)`; the
  `firmware` is any `esp_idf_firmware` target (the rule reads only `EspIdfFirmwareInfo`).

## Requirements

### Core Capabilities

- `esp_idf_qemu_test(name, firmware, expect, timeout_s = 30)`:
  1. merges the firmware's flash images into one 4 MB image
     (`esptool merge-bin --fill-flash-size 4MB`, run through the hermetic `idf_python`);
  2. boots it with `qemu-system-<arch> -nographic -machine <qemu_machine> -drive
     file=<image>,if=mtd,format=raw -nic none`, pointing QEMU's BIOS search (`-L`) at the chip
     ROMs the build produces;
  3. passes when every `expect` string appears on the UART, in order, before `timeout_s`.
- Supported chips: **esp32** (`qemu-system-xtensa`) and **esp32c3** (`qemu-system-riscv32`).
  A firmware whose chip has no QEMU machine (esp32c6, esp32h2) fails at **analysis** with a
  message that names the chip.
- QEMU is the Espressif fork tag `esp-develop-9.2.2-20260417`, configured with
  `--target-list=xtensa-softmmu,riscv32-softmmu` and no SDL, audio, slirp, gtk, vnc or opengl.

### Developer Experience

- Clear attributes: `name`, `firmware`, `expect` (the texts, in order), `timeout_s`.
- On failure the test prints the first missing `expect` and the full UART log, so a failing boot
  is diagnosable from the CI log alone.
- A minimal working example: [`examples/hello_esp32`](../../examples/hello_esp32/) `//:boot_test`.

### Hermeticity

- No host library is linked: the QEMU binaries and their dependencies are built from pinned
  sources with static linking; `ldd` on the binaries shows only the host libc components of the
  zig target (libm/libc/libresolv/libpthread/libdl/librt) on Linux, and `otool -L` only
  `libSystem.B.dylib` and `libiconv.2.dylib` (the system iconv, outside libSystem) on macOS
  arm64. The boot tests run on Linux x86_64, Linux arm64 and macOS arm64. Every source archive
  is pinned with `sha256` in `esp_idf/qemu/sources.bzl`; the list and versions are in
  [Architecture § QEMU](../architecture.md#qemu).
- No build action downloads anything at build time: the sources come from the `esp_idf` module
  extension, and the builds run with the pinned cmake-era tools of `rules_foreign_cc` (its ninja
  and make) and QEMU's own vendored meson wheel.

## API

### Rule

- `esp_idf_qemu_test(name, firmware, expect, timeout_s = 30, visibility = None, tags = None)`
  - `firmware`: a target providing `EspIdfFirmwareInfo`.
  - `expect`: texts that must appear on the UART, in this order.
  - `timeout_s`: seconds to wait for every `expect` (default 30).

Exported from `@bazel_esp_idf//esp_idf:defs.bzl`.

## Integration Example

```python
# BUILD.bazel
load("@bazel_esp_idf//esp_idf:defs.bzl", "esp_idf_firmware", "esp_idf_qemu_test")

esp_idf_firmware(
    name = "hello_esp32_src",
    srcs = ["main/hello.c"],
    chip = "esp32",
    sdkconfig = "sdkconfig.defaults",
)

esp_idf_qemu_test(
    name = "boot_test",
    expect = [
        "ESP-IDF v6.1.1 2nd stage bootloader",
        "Calling app_main()",
        "Hello from bazel_esp_idf",
    ],
    firmware = ":hello_esp32_src",
)
```

The consumer `MODULE.bazel` setup is the one in [`README.md`](../../README.md#consumer-setup) —
nothing extra for a boot test.

## Acceptance Criteria

### Functional

- ✅ `examples/hello_esp32//:boot_test` boots the real firmware and sees the bootloader line,
  `Calling app_main()` and the app's own log line.
- ✅ A missing `expect` fails within the timeout and the output names the missing text and prints
  the UART log; expects out of order fail.
- ✅ esp32c6 / esp32h2 fail at analysis with the chip named.
- ✅ The runner logic is tested deterministically against a fake emulator
  (`//esp_idf/private:qemu_runner_test`), the QEMU build by the machines query
  (`//esp_idf/qemu:qemu_machines_test` — `-machine help` lists esp32 / esp32c3, `--version`
  reports 9.2.2).

### Hermeticity

- ✅ The QEMU binaries load no host library (only the zig target's libc components; on macOS
  libSystem and the system's libiconv).
- ✅ The QEMU build and the boot tests run on Linux x86_64, Linux arm64 and macOS arm64.

## Related Documentation

- [Architecture](../architecture.md) § QEMU — the build, the dependency list and where each
  pinned source comes from.
- [Firmware](firmware.md) — the `EspIdfFirmwareInfo` provider a boot test consumes.
