# 2026-11-28 — Which ESP-IDF does `examples/esp_idf` target: the IDF-5 the plan and tests assume, or the IDF 6.1.1 the pinned archive ships?

**Kind:** Product
**Source:** `docs/1-WIP/2026-11-28-bzlmod-n8-esp-idf-example.md` (PR #10, stack `#bzlmod` node 8/9)
**Asked by:** `/green` row 3 — implementer run, `#yolo`, GLM · flash
**Touches:** `examples/esp_idf/MODULE.bazel` (the `esp_idf` `http_archive` pin), `examples/esp_idf/main/app_main.c`, `examples/esp_idf/tests/elf_symbols.sh`
**Status:** Awaiting supervisor
**Decision:** none — the run stopped on this question (green.md row 3 ⛔, STATUS: question)

## Question

The changeset and the Red-row test suite are written for **ESP-IDF 5**, but the archive the
changeset pins ships **ESP-IDF 6.1.1**. Concretely:

- `examples/esp_idf/MODULE.bazel` pins `esp32-libs-4.0.0.zip` from the arduino-esp32 **4.0.0**
  release (sha256 `2dd19392…d927`). That package is the prebuilt libraries of **esp-idf v6.1.1**:
  its `versions.txt` says `esp-idf: v6.1.1`, and its only `esp_idf_version.h`
  (`include/esp_common/include/esp_idf_version.h`) unconditionally `#define`s
  `ESP_IDF_VERSION_MAJOR 6`.
- The Red-row compile check — which must not be changed — asserts the opposite:
  `main/app_main.c` line 7: `_Static_assert(ESP_IDF_VERSION_MAJOR == 5, "this example expects ESP-IDF 5")`.
- The Red-row symbol test demands the **IDF-5 logging entry point**: `tests/elf_symbols.sh` must
  find `esp_log_write` in the ELF's `.symtab`. In IDF 6 the log API was reworked — the linked ELF
  defines `esp_log`, `esp_log_level_set`, … but **no `esp_log_write`**.

So the example as planned cannot go green with the archive as pinned: with the implementation
complete (`examples/esp_idf/idf.BUILD`), the build stops exactly at the `_Static_assert` (verified:
`tmp/verify2.log`, compile fails with `static assertion failed: "this example expects ESP-IDF 5"`),
and with that assert flipped locally the app links into a full Xtensa ELF where
`app_main` and `call_start_cpu0` are defined but `esp_log_write` is not (`tmp/verify2.log`,
`//:app_symbols_test` failed, 2/3 tests pass in both `fastbuild` and `-c opt`).

## Options as asked

| | Option | Consequence |
|---|---|---|
| a) **(recommended)** | Repin `esp_idf` to an IDF-5-based package — the arduino-esp32 **3.3.x** line ships `esp32-libs-3.3.x.zip` built from ESP-IDF 5.x (assets verified to exist up to `esp32-libs-3.3.13.zip`). The example then matches its plan: `_Static_assert(== 5)` passes and `esp_log_write` links. Needs a new URL + sha256 and a regenerated `idf.BUILD` (the package's `flags/*`, `include/`, `lib/`, `ld/` layout must be re-read; the mechanism in `idf.BUILD` carries over). | Keeps every frozen test as written; the changeset's "ESP-IDF 5" story stays true. |
| b) | Keep `esp32-libs-4.0.0` (ESP-IDF 6.1.1) and change the tests — the `_Static_assert` to `== 6` and `esp_log_write` to the IDF-6 API (`esp_log`). | The example demonstrates *current* IDF, but two Red-row tests change after the fact, against the plan's "ESP-IDF 5" wording. |

**Asker's pick:** none made — under `#yolo` the ask becomes this record; the run stopped.

## What was built on it

Nothing depends on the pick yet: `examples/esp_idf/idf.BUILD` (commit pending on this branch) is
written from the 4.0.0 package's `flags/*` files, but its structure (includes from `flags/includes`,
defines from `flags/defines`, `cc_import` per `lib/*.a` + the `qio_qspi` `libspi_flash.a`,
`$(locations :libs)` inside `-Wl,--start-group…--end-group`, `-T$(execpath ld/…)` scripts,
`flags/ld_flags` verbatim) is package-independent and regenerates from whichever package is pinned
(`tmp/gen_idf_build.py` regenerates it from an extracted repo). The compile-flags split into
`cc.target(copts/cxxopts)` in `examples/esp_idf/MODULE.bazel` follows the same package's
`flags/c_flags` / `flags/cpp_flags` and would be re-derived for a 3.3.x pin.

## To override

- Pick (a): swap the `http_archive` url/sha256 for the chosen 3.3.x asset, re-run
  `tmp/gen_idf_build.py` against the newly extracted repo, re-derive the `cc.target` flag lists,
  re-run `BAZEL_STARTUP_OPTS=--nohome_rc tests/run_examples.sh esp_idf`. No test changes. Roughly
  a quarter-hour of mechanical work plus the download.
- Pick (b): edit `main/app_main.c`'s `_Static_assert` and `tests/elf_symbols.sh`'s expected symbol
  (the test file itself lists the symbol in its args via `examples/esp_idf/BUILD.bazel`
  `app_symbols_test`), re-run the example. The Red row's "IDF-5" wording in the changeset and PR
  body must be revised too.
