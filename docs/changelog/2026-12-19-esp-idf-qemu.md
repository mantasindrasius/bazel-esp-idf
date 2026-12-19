# esp_idf_qemu_test — firmware boots in Espressif QEMU built from source

**Date:** 2026-12-19
**Feature:** QEMU tests

`bazel_esp_idf` gained `esp_idf_qemu_test(name, firmware, expect, timeout_s = 30)`: the rule
boots a firmware in Espressif's QEMU and passes when every expected UART line appears, in order.
Supported chips are esp32 (`qemu-system-xtensa`) and esp32c3 (`qemu-system-riscv32`); a chip
with no QEMU machine (esp32c6, esp32h2) fails at analysis with the chip named. On failure the
test prints the first missing expect and the UART log.

QEMU is the Espressif fork tag `esp-develop-9.2.2-20260417`, built from source on the zig host
toolchain with statically linked dependencies built from sha256-pinned source archives (glib,
zlib, libffi, pixman, pkgconf, dtc's libfdt, libgcrypt) — the prebuilt Espressif binary loads 14+
host shared libraries and was never an option. The binaries load no host library, only the zig
target's libc components. The working example is `examples/hello_esp32//:boot_test`, which boots
the real firmware and checks the bootloader line, `Calling app_main()` and the app's log line.
