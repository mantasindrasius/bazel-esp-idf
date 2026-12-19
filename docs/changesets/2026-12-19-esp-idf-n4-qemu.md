# esp_idf_qemu_test — QEMU from source, hermetic boot tests

**Date:** 2026-12-19
**Type:** Feature
**Files:** `esp_idf/qemu/` (`build.bzl`, `build_deps.sh`, `build_qemu.sh`, `sources.bzl`,
`BUILD.bazel`, `qemu_machines_test.sh`), `esp_idf/extensions.bzl`, `esp_idf/defs.bzl`,
`esp_idf/private/qemu_test.bzl`, `esp_idf/private/qemu_runner.py`,
`esp_idf/private/qemu_runner_test.sh`, `esp_idf/private/testdata/` (`fake_qemu.sh`,
`uart_hello.txt`), `esp_idf/tests/` (`fake_firmware.bzl`, `qemu_test_analysis_test.bzl`,
`testdata/fake.bin`, `testdata/fake.elf`), `esp_idf/private/BUILD.bazel`,
`esp_idf/tests/BUILD.bazel`, `MODULE.bazel`, `examples/hello_esp32/BUILD.bazel`

`esp_idf_qemu_test(name, firmware, expect, timeout_s)` boots an `EspIdfFirmwareInfo` firmware in
Espressif's QEMU fork, built from source on the zig host toolchain (`esp-develop-9.2.2-20260417`,
xtensa + riscv32 softmmu, minimal features), and passes when every expected UART line appears in
order before the timeout; a failure prints the first missing expect and the UART log. esp32 and
esp32c3 are supported; esp32c6 and esp32h2 fail at analysis naming the chip. The QEMU binaries
and their dependencies load no host library.

## Decisions carried out of the changeset

- **The dependency list grew past the plan's, and every addition is recorded.** The plan named
  glib, pixman, zlib and "maybe libgcrypt"; the spike's list is in
  [Architecture § QEMU](../architecture.md#qemu), every archive sha256-pinned in
  `esp_idf/qemu/sources.bzl`. The plan did **not** name these four, each needed for a concrete
  reason:
  - **pkgconf 2.3.0** — the pkg-config program of every meson setup (glib, pixman, zlib, pcre2)
    and of QEMU's own configure; without it no `dependency()` lookup resolves.
  - **libffi** (gstreamer's meson port) — glib cannot build without it (its GObject FFI); glib's
    own `libffi.wrap` points at this port.
  - **dtc 1.7.0 / libfdt** — the riscv32 machines' flattened device tree; QEMU's meson finds it
    with `cc.find_library('fdt')`. Only libfdt is compiled: dtc's own meson build names its
    shared and static library identically and fails.
  - **libgpg-error 1.62** — libgcrypt's prerequisite library; libgcrypt 1.12.5 does not build
    without it.
  glib's own subprojects (pcre2 10.44, gvdb, proxy-libintl) and QEMU's (keycodemapdb,
  berkeley-softfloat-3, berkeley-testfloat-3) are likewise pinned and overlaid by the build
  script — what the parents' wrap files would fetch, with their `packagefiles` patches applied.
- **The esp32 machine does need libgcrypt** (the "maybe" resolved yes): its flash-encryption,
  AES and RSA models `#include <gcrypt.h>`. libgcrypt 1.12.5 and libgpg-error 1.62 are autotools
  builds driven by `rules_foreign_cc`'s pinned make (`tools.make(mode = "source")` — 0.17 has no
  binary make, so the tools tags switched from `noop`; the example workspaces repeat the tags and
  pick the change up). libgcrypt's jitter entropy collector is disabled (`--disable-jent-support`):
  it insists on -O0, where zig cc references `__ubsan` handlers its runtime does not provide; the
  esp32 machine uses gcrypt's ciphers and hashes and never runs its RNG paths.
- **QEMU's build system is meson** (no CMake build exists upstream), so the build is a hermetic
  meson+ninja action using rules_foreign_cc's pinned ninja and QEMU's vendored meson 1.5.0 wheel —
  no separate meson download. Three patches to the pinned QEMU source, applied by the build
  script: two `cc.find_library` calls get `dirs:` (the bare calls search only the compiler's own
  directories), and the slirp `declare_dependency` wrapper is guarded on `slirp_dep.found()` (the
  fork's wrapper loses the disabled feature's not-found state, which would fail the link).
- **The zig host compiler needed four small wrapper behaviours** in the build scripts (drop
  `-cpp`, drop `-Werror`, answer `-Wl,--version` as lld, add `-x c` to stdin preprocessor probes)
  and `-UNDEBUG` for QEMU (zig cc defines NDEBUG at -O2; `osdep.h` refuses it).
- **The runner's command line is fixed by its test**: `--qemu`, `--machine`, `--timeout`,
  repeated `--flash <offset>=<file>` and `--expect <text>`. Its failure path is tested against a
  fake emulator script, not a real timeout race.
- **`fake_esp_idf_firmware` (`esp_idf/tests/fake_firmware.bzl`) is real test infrastructure**,
  written here because this node needs it first and reused by the successor PR (#6): tiny
  checked-in images at the chip's `bootloader_offset`, 0x8000 and 0x10000, and a stand-in ELF.
- **Verification ran on Linux x86_64 locally and macOS arm64 in CI**: the macOS proof was a
  `#forcebuild` run (ce27afa, run 50528975454, started from a `#forcebuild` PR comment while the
  PR was a draft — CI build checks run only on ready PRs and `main`). Its acceptance job,
  `example (hello_esp32)` (`boot_test` + `qemu_machines_test` against the real QEMU build),
  **passed**; its `root (build + test)` job failed on a transient pixman fetch timeout
  (`cairographics.org`) and its `source build` job failed after a **successful** ESP-IDF build —
  the base's stripped-`PATH` harness hit `env: 'node': No such file or directory` on the macOS
  runner (pr-3-esp-idf's CI scope, not this PR's files). The ready-for-review CI re-runs both on
  the new head.
