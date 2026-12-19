# Flash and monitor

## Overview

Every firmware the module builds — every `esp_idf_firmware` target — comes with two `bazel run`
targets: `<name>.flash` writes the firmware to a board with the hermetic esptool, and
`<name>.monitor` opens the serial monitor with the hermetic esp-idf-monitor. Neither needs ESP-IDF,
a Python environment or a toolchain installed on the host: both tools come from the module's
hermetic IDF Python and its `idf_pip` lock (design goal G7).

## Technical Context

### Problem Statement

Flashing and monitoring are the day-to-day loop of firmware work. The reference setup runs
`idf.py flash monitor` with the host Python; a consumer of this module must not need a host
Python, `pip install`ed esptool, or an ESP-IDF checkout.

### Target Consumers

- **Consumer type**: a Bazel module building ESP-IDF firmware with `esp_idf_firmware`
- **Integration point**: none — the targets are generated; a consumer runs them with
  `bazel run`

## Requirements

### Core Capabilities

- **`<name>.flash`** — runs `idf_python -m esptool --chip <chip> write-flash <offset> <image> …`,
  one pair per entry of the firmware's `EspIdfFirmwareInfo.flash_args`, in ascending offset order
  (esp32: bootloader `0x1000`, partition table `0x8000`, app `0x10000`).
- **`--dry-run`** — `bazel run :<name>.flash -- --dry-run` prints the esptool command line (the
  runfiles paths of the files) and runs nothing. The flag may appear anywhere in the arguments and
  is never forwarded to esptool.
- **`<name>.monitor`** — runs
  `idf_python -m esp_idf_monitor --toolchain-prefix <bundle bin_dir>/<tool_prefix> <elf>`, so
  panic backtraces are decoded with the chip's own toolchain.
- **Extra arguments pass through** — everything after `--` reaches the tool unchanged and after
  the firmware files: `bazel run :app.flash -- -p /dev/ttyUSB0 -b 921600`. esptool's defaults for
  baud rate and flash mode apply unless overridden this way.
- **Hermetic** — the launchers run only `//esp_idf/private:idf_python` and the files they carry in
  runfiles; no host Python, no host esptool.

### Hermeticity

No action touches the host: esptool and esp-idf-monitor are the versions pinned in the `idf_pip`
lock, run through `idf_python`; the firmware files and the toolchain bundle come from runfiles.

## What a consumer writes

Nothing beyond the firmware itself — the macro creates both targets:

```starlark
esp_idf_firmware(
    name = "app",
    chip = "esp32",
    srcs = [...],
    sdkconfig = "sdkconfig.defaults",
)
```

```sh
bazel run //:app.flash -- -p /dev/ttyUSB0        # write the firmware to the board
bazel run //:app.flash -- --dry-run              # print the esptool command, run nothing
bazel run //:app.monitor -- -p /dev/ttyUSB0      # open the serial monitor
```

## API

- `esp_idf/private/flash.bzl` — `esp_idf_flash(name, firmware)` and
  `esp_idf_monitor(name, firmware, toolchain_bundle = None)`, both executable rules that read only
  `EspIdfFirmwareInfo` (and, for the monitor, the chip's `EspIdfToolchainBundleInfo`). Direct use
  is rarely needed: the `esp_idf_firmware` macro creates `<name>.flash` and `<name>.monitor`
  automatically.
- `esp_idf/private/flash.sh.tpl`, `esp_idf/private/monitor.sh.tpl` — the POSIX `sh` launcher
  templates the rules expand.

## What CI proves and what it does not

CI has no serial device. The proof is:

- `//esp_idf/tests:flash_dry_run_test` — `--dry-run -p /dev/ttyUSB0` on a fake firmware prints the
  exact esptool command: `--chip esp32 write-flash`, the chip's offsets with the firmware's files
  in ascending order, and `-p /dev/ttyUSB0` passed through after the files.
- `//esp_idf/tests:monitor_help_test` — the monitor launcher's `--help` exits 0 and prints
  esp_idf-monitor's usage.
- `examples/hello_esp32` `//:hello_esp32_src_flash_dry_run_test` — the dry run through the macro
  names the real firmware's files.

What is **not** proved: esptool's serial protocol against a real board, and the monitor reading a
UART. A real-device check needs a runner with a board on USB; it is recorded as a future
enhancement (`docs/todo/2026-12-19-esp-idf-real-device-flash-check.md`).

## Acceptance Criteria

### Functional
- ✅ **Completed**: `.flash --dry-run` prints `--chip <chip> write-flash` with every `flash_args`
  offset and file in ascending order — `//esp_idf/tests:flash_dry_run_test`
- ✅ **Completed**: extra arguments reach esptool unchanged and `--dry-run` is not forwarded —
  the same test's `-p /dev/ttyUSB0` assertion
- ✅ **Completed**: `.monitor --help` exits 0 through the hermetic esp-idf-monitor —
  `//esp_idf/tests:monitor_help_test`
- ✅ **Completed**: every `esp_idf_firmware` has `.flash` and `.monitor` — the macro wiring,
  `examples/hello_esp32` `//:hello_esp32_src_flash_dry_run_test`

## Dependencies

- The firmware rules — `EspIdfFirmwareInfo` (`chip`, `elf`, `flash_args`); the monitor also reads
  the chip's `EspIdfToolchainBundleInfo` (`bin_dir`, `tool_prefix`)
- `//esp_idf/private:idf_python` and the `idf_pip` lock — `esptool` v5 (`write-flash` spelling)
  and `esp_idf_monitor`

## Related Documentation
- [Architecture](../architecture.md)
- [Toolchains](toolchains.md) — the hermetic Python the launchers run through
