# ESP-IDF on the gcc family — `examples/esp_idf` with the prebuilt ESP-IDF 5 libraries

**Date:** 2026-11-28
**Feature:** Toolchains

Proved ESP-IDF support without Arduino: a pure ESP-IDF app (`app_main`, a
FreeRTOS task, `ESP_LOGI`) compiles with Espressif's current xtensa gcc
14.4.0 (`esp-14.4.0_20261030`, `xtensa-esp32-elf-*` dynconfig compilers,
used through the gcc family with `tool_prefix` and the new opt-in
`{archive_root}` compiler-env placeholder) against the ESP-IDF 5 headers
and links with Espressif's prebuilt ESP-IDF 5 libraries and linker scripts
for esp32 (`esp32-libs-3.3.13`, esp-idf v5.5.6, published with the
arduino-esp32 3.3.13 release and used without Arduino) into a complete
Xtensa ELF. The example's `idf.BUILD` — include directories, defines,
compile/link flags and the 148+3 prebuilt libraries plus the
`qio_qspi/libspi_flash.a` flash-mode variant — is generated from the
package's own `flags/*`, the same recipe `idf.py` would produce. Three
sh_tests check the ELF: `e_machine` 94, `.symtab` defines `app_main`,
`call_start_cpu0` and `esp_log_write`, non-zero `e_entry`; the app's
compile pins the ESP-IDF major version with `_Static_assert(== 5)`. The
example is Linux-only (the compiler archive is) and is excluded from the
macOS CI workflow.

**Deferred answers** — decided under `#yolo`, awaiting review at wrap:
- `docs/deferred-answers/2026-11-28-esp-idf-generation-idf5-vs-idf6.md` — which ESP-IDF does `examples/esp_idf` target: the IDF-5 the plan and tests assume, or the IDF 6.1.1 the originally pinned archive ships? → repin both archives to the arduino-esp32 3.3.13 pair (esp-idf 5.x); supervisor's pick, built on
