# The ESP-IDF example — Espressif's xtensa gcc 14 and the prebuilt ESP-IDF 5 libraries

**Date:** 2026-11-28
**Type:** Feature
**Files:** `examples/esp_idf/`, `cc/private/hub_repo.bzl`, `cc/extensions.bzl`, `.github/workflows/ci-macos.yml`, `docs/features/toolchains.md`

Proved ESP-IDF support without Arduino (node n8 of the `#bzlmod` stack,
PR [#10](https://github.com/mantasindrasius/bazel-cc-hermetic/pull/10)):
`examples/esp_idf` compiles a pure ESP-IDF app (`app_main`, a FreeRTOS
task, `ESP_LOGI`) with Espressif's xtensa gcc 14.4.0
(`esp-14.4.0_20261030`, the arduino-esp32 3.3.13 release's toolchain,
sha256 `d7b9ee77…dd8c`) — a `gcc`-family compiler with
`tool_prefix = "xtensa-esp32-elf-"` — against the ESP-IDF 5 headers and
links it with Espressif's prebuilt ESP-IDF 5 libraries and linker scripts
for esp32 (`esp32-libs-3.3.13.zip`, sha256 `5c560afd…230e`, esp-idf
v5.5.6, used without Arduino) into a complete Xtensa ELF. The
`idf.BUILD` of the `esp_idf` `http_archive` is generated from the
package's own `flags/*` (defines, includes, `c_flags`, `cpp_flags`,
`ld_flags`, `ld_scripts`, `ld_libs`): the `cc.target`'s `copts`/`cxxopts`
re-derive from `flags/c_flags`/`flags/cpp_flags` (shared flags to `copts`,
C++-only ones to `cxxopts`, quoted defines escaped into the `copts`), and
the BUILD's lists name the 148 `lib/*.a`, the `bt`/`phy`/`rtc` archives
the package ships in `ld/`, the `qio_qspi/libspi_flash.a` flash-mode
variant, the `ld/*.ld` scripts and the shipped `qio_qspi` sdkconfig.

One `cc/` change: the opt-in `{archive_root}` placeholder for
`cc.compiler(env = …)` values. The esp gcc's dynconfig resolves its own
install prefix absolutely, which puts machine-specific absolute paths into
every depfile and fails Bazel's absolute-path inclusion check; the
compiler declares `env = {"GCC_EXEC_PREFIX": "{archive_root}/lib/gcc/"}`,
rendered in `cc/private/hub_repo.bzl` as a per-`(compiler, host)` `cc_args`
whose `env` substitutes the archive repository's `:root` directory label —
no generated repository path is hardcoded. Opt-in and inert for every
compiler that does not set it: `tests/run_examples.sh` re-ran green for
zig, clang, gcc, arduino_esp32 and wasi after the change.

A detail the 3.3.13 pair needed: in the ESP-IDF 5.5 log component the
`ESP_LOGx` macros call the `esp_log` entry and no longer reference the
compatibility entry `esp_log_write`, so archive selection drops it and the
symbol test cannot pass — `idf.BUILD` anchors it with `-u esp_log_write`,
the same way the package's own `flags/ld_flags` anchors keep their
components' entry points.

`tests/run_examples.sh esp_idf` is green in both `fastbuild` and `-c opt`
(3/3 tests each: `app_elf_machine_test`, `app_symbols_test`,
`app_entry_test`). `.github/workflows/ci-macos.yml` excludes `esp_idf`
on macOS (Linux-only compiler archive); Linux CI runs it as its own
`example (esp_idf)` check.

**Verification:** V1-fail→pass — `tests/run_examples.sh esp_idf` red at
commit 2 (empty `idf.BUILD` stub, `esp_log.h` not found), green after
`/green`; locally `BAZEL_STARTUP_OPTS=--nohome_rc tests/run_examples.sh`
green for all examples (arduino_esp32, clang, esp_idf, gcc, wasi, zig) in
both modes, and root `bazel --nohome_rc build //...` passes.

**Deferred answers** — decided under `#yolo`, awaiting review at wrap:
- `docs/deferred-answers/2026-11-28-esp-idf-generation-idf5-vs-idf6.md` (Product) — which ESP-IDF does `examples/esp_idf` target: the IDF-5 the plan and tests assume, or the IDF 6.1.1 the originally pinned `esp32-libs-4.0.0` ships → repin both archives to the arduino-esp32 3.3.13 pair (esp-idf 5.x) (supervisor)
- `docs/deferred-answers/2026-11-28-esp-gcc15-dynconfig-gcc-exec-prefix.md` (Technical) — the esp gcc dynconfig resolves its install prefix absolutely, so every compile fails Bazel's absolute-path hermeticity check → the opt-in `{archive_root}` placeholder for `cc.compiler(env = …)`, implemented in `cc/private/hub_repo.bzl` (supervisor)
