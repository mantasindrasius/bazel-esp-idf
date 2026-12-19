# esp_idf_firmware — ESP-IDF v6.1.1 built from source

**Date:** 2026-12-19
**Feature:** Firmware

`bazel_esp_idf` gained `esp_idf_firmware(name, chip, srcs, sdkconfig)`: with an `sdkconfig`, the
rule runs ESP-IDF v6.1.1's own CMake build of the project's sources inside Bazel and produces the
app `.bin`, the ELF, the bootloader, the partition table and the flash offsets, handed to the
consumer as `EspIdfFirmwareInfo` (the one provider the later flash, QEMU and parity features
read). The build is hermetic — no host git, Python, cmake, ninja or compiler reaches the action —
and reproducible: the same inputs give the same `.bin` bytes on a stripped host `PATH`. An
`sdkconfig` that names another chip fails the build before CMake runs, naming both values; the
first chip is esp32, with esp32c3, esp32c6 and esp32h2 following the same path through their
toolchains.

The working example is `examples/hello_esp32`, whose byte-level checks (ELF machine, image
structure, partition table, flash offsets, no embedded build path) run as Bazel tests and in a
`source-build` CI job together with a stripped-`PATH` reproducibility run and an action-scope
check.
