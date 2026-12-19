# Prebuilt build path — `esp_idf_firmware` without `sdkconfig`

**Date:** 2026-12-19
**Feature:** [Firmware](../features/firmware.md)

`esp_idf_firmware` without an `sdkconfig` attribute built the firmware natively in Bazel: the app
is a `cc_binary` on the chip's hermetic gcc toolchain, linked against Espressif's prebuilt
ESP-IDF v6.1.1 libraries (arduino-esp32 4.0.0 `<chip>-libs`, four chips, every archive pinned
with `sha256`). A repository rule generated each package's BUILD file from its `flags/*`, so a
version bump is a pin change. The outputs are the same as the source path's — ELF, app `.bin`,
bootloader `.bin`, partition table `.bin` and `flash_args` — under the same
`EspIdfFirmwareInfo` provider, so flash, monitor and QEMU work on both paths unchanged. The
packages compile INFO logs out, so the prebuilt path's UART shows the app's ERROR-level lines
only. The old IDF-5 example (`examples/esp_idf_legacy`) was deleted;
`examples/hello_esp32:hello_esp32_pre` (IDF 6.1.1) replaced it, proved by ELF, image, symbol and
QEMU boot tests beside the source-path tests. The prebuilt path supports neither a custom
`sdkconfig` nor managed components — those stay on the source path.

**Deferred answers** — decided under `#yolo`, awaiting review at wrap:

- `docs/deferred-answers/2026-12-19-esp-idf-prebuilt-uart-log-level.md` — the shipped packages
  compile out INFO logs, so the planned three UART lines are unreachable; what does the boot
  test expect and what does `hello.c` log? → a) `hello.c` logs at ERROR; `boot_test_pre` expects
  the app's own line
