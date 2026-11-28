# 2026-11-28 — Which ESP-IDF does `examples/esp_idf` target: the IDF-5 the plan and tests assume, or the IDF 6.1.1 the pinned archive ships?

**Kind:** Product
**Source:** `docs/1-WIP/2026-11-28-bzlmod-n8-esp-idf-example.md` (PR #10, stack `#bzlmod` node 8/9)
**Asked by:** `/green` row 3 — implementer run, `#yolo`, GLM · flash
**Touches:** `examples/esp_idf/MODULE.bazel` (the `esp_idf` `http_archive` pin), `examples/esp_idf/main/app_main.c`, `examples/esp_idf/tests/elf_symbols.sh`
**Status:** Awaiting review
**Decision:** c) repin both archives to the arduino-esp32 3.3.13 pair (esp-idf 5.x) — supervisor's pick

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

## Supervisor review

**Reviewed by:** `/yolo-pr-stack` orchestrator, claude-opus-5-5
**Verdict:** Refined

| | Option | Consequence |
|---|---|---|
| c) **(supervisor's pick)** | Repin BOTH archives to the arduino-esp32 3.3.13 pair (ESP-IDF 5.x): libraries `https://github.com/espressif/arduino-esp32/releases/download/3.3.13/esp32-libs-3.3.13.zip`, sha256 `5c560afdcd770345b4714f087d4ec3a3e4a1e7ab0dc078bdab469456974a230e`; toolchain `https://github.com/espressif/crosstool-NG/releases/download/esp-14.4.0_20261030/xtensa-esp-elf-14.4.0_20261030-x86_64-linux-gnu.tar.gz`, sha256 `d7b9ee77762856423645c17a72d83d6cb143ae3c33ccc921138e9cd4cb69dd8c` | Keeps the ESP-IDF 5 the plan and the developer's choice named; libraries and compiler come from the same release, so ABI and newlib match; the red tests stay unchanged; the toolchain is 144 MB instead of 334 MB |

**Supervisor's pick:** c) — the developer chose this layer from an option that said ESP-IDF 5.x; the planner pinned the wrong package line (4.0.0 is IDF 6). Repinning the pair is a correction of the plan, not of the tests.

## What was built on it

The pick is built: `examples/esp_idf/MODULE.bazel` pins the 3.3.13 pair (`esp32-libs-3.3.13.zip`,
sha256 `5c560afd…230e`, and `xtensa-esp-elf-14.4.0_20261030`, sha256 `d7b9ee77…dd8c`), and
`examples/esp_idf/idf.BUILD` is regenerated from the 3.3.13 package's `flags/*` (the compile flags
of the `esp32` `cc.target` in `MODULE.bazel` re-derived from its `flags/c_flags` / `flags/cpp_flags`
— gcc 14.4 compiles with `-std=gnu17`/`gnu++2b`). The `_Static_assert(ESP_IDF_VERSION_MAJOR == 5)`
passes and the app links; with the example green, the whole example is the work standing on the
pick. One wrinkle the pick could not see: in the 5.5 log component `ESP_LOGx` calls the `esp_log`
entry, so the test's `esp_log_write` needs the `-u esp_log_write` anchor in `idf.BUILD`'s linkopts
(see the changeset's `## Decisions & Trade-offs`).

## To override

- Back to (a) keep `4.0.0` (IDF 6): revert the two pins in `examples/esp_idf/MODULE.bazel`, rerun
  `tmp/gen_idf_build.py` against the re-extracted package, re-derive the `cc.target` flags, and
  change `main/app_main.c`'s `_Static_assert` to `== 6` and `app_symbols_test`'s expected symbol
  from `esp_log_write` to `esp_log`. The 15.2.0 toolchain also needs the `GCC_EXEC_PREFIX` env of
  the other record (already built and reusable). Roughly an hour.
- Back to (b) bless IDF 6: only the two test edits above plus the pin revert of the toolchain line
  if the 4.0.0-indexed toolchain is preferred.
