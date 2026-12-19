# 2026-12-19 — The prebuilt path's UART: the shipped packages compile out INFO logs — what does `boot_test_pre` expect, and what does `hello.c` log?

**Kind:** Product
**Source:** `docs/1-WIP/2026-12-19-esp-idf-n6-prebuilt-path.md` (PR #7, stack `#esp-idf` node 6/10)
**Asked by:** `/green` Green row — implementer run, `#yolo`
**Touches:** `examples/hello_esp32/main/hello.c`, `examples/hello_esp32/BUILD.bazel` (`boot_test_pre`)
**Status:** Awaiting review
**Decision:** `hello.c` logs at ERROR level; `boot_test_pre` expects the app's own line only — the red step's three expected lines are unreachable with the shipped artifacts

## Question

The changeset says `hello_esp32_src` and `hello_esp32_pre` "both boot in QEMU with the same
expected lines": `ESP-IDF v6.1.1 2nd stage bootloader`, `Calling app_main()`,
`Hello from bazel_esp_idf`. With the real 4.0.0 packages, **none of the three can appear on the
prebuilt path's UART**:

- `strings` on the shipped bootloader ELF finds no `2nd stage` — the package's
  `CONFIG_BOOTLOADER_LOG_LEVEL=1` (ERROR) compiled the banner out;
- `strings` on the shipped `libesp_system.a`/`libfreertos.a` finds no `Calling app_main()` — the
  same sdkconfig compiles the startup log out of the libraries;
- the app's own `ESP_LOGI` is compiled out too: the package's sdkconfig sets
  `CONFIG_LOG_DEFAULT_LEVEL=1` and `CONFIG_LOG_MAXIMUM_LEVEL=1`, and the format string
  `Hello from bazel_esp_idf` is absent from the linked ELF — no runtime
  `esp_log_level_set` can resurrect code that is not there.

The source path prints all three lines because its IDF build compiles from source with the
project's own log levels.

## Options as asked

| | Option | Consequence |
|---|---|---|
| a) **(picked)** | `hello.c` logs with `ESP_LOGE` (the one level the shipped configuration emits, and the source path prints it too), and `boot_test_pre` expects `Hello from bazel_esp_idf` — the app's own line, which proves the images booted and the app ran | One `main/hello.c` for both paths, both boot tests stay strong (the expected line can only come from the app's own log call), no configuration is falsified. The example logs at ERROR level, which reads oddly for a hello-world |
| b) | Keep `ESP_LOGI` and weaken `boot_test_pre` to expect a ROM line (for example `rst:0x1 (POWERON_RESET)`) | The test no longer proves the app ran — the ROM prints those lines for any flashed images |
| c) | Make the prebuilt path compile the app against a rewritten `sdkconfig.h` with INFO logs | Falsifies the package's configuration: the prebuilt libraries were built with the shipped levels, and rewriting their header makes the BUILD claim a configuration the artifacts do not have |

**Asker's pick:** a) — the shipped configuration is what the prebuilt path exercises, and ERROR is
the level it emits; the boot test keeps its strong assertion.

## What was built on it

- `examples/hello_esp32/main/hello.c`: `ESP_LOGE(TAG, "Hello from bazel_esp_idf")` with a comment
  naming this record; both boot tests expect the same line and both pass.
- `examples/hello_esp32/BUILD.bazel`: `boot_test_pre` expects `Hello from bazel_esp_idf`.

## To override

- c): raise the log levels in a generated `sdkconfig.h` the repo rule writes; the packages'
  artifacts stay as shipped, but the BUILD then claims a configuration they were not built with.
- b): revert `hello.c` to `ESP_LOGI` and expect the ROM line; the boot test weakens to
  "the ROM ran".
