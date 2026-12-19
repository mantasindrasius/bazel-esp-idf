# Changeset: Prebuilt path — `esp_idf_firmware` without `sdkconfig` links against arduino-esp32 4.0.0 libs; the legacy example migrates

**Date**: 2026-12-19
**Status**: 🚧 In Progress
**Type**: Feature
**Behaviour**: adds
**Complexity**: 5 — several row-4 signals at once: a public rule API change (the macro's no-`sdkconfig` branch), four new pinned archives with a repo rule that generates their BUILD files, more than one chip, and an example migration from IDF 5.5 to IDF 6.1.1 with the old example deleted

## Workflow

- [wf 1] ✅ 2026-12-19 `/plan-red` Plan — PRD, changeset, initial discovery · PRD + this file @ `79268b2`
  - [x] Record initial discovery
  - [x] Cross-check docs/todo/ and docs/code-issues/
  - [x] Create/update PRD documentation
  - [x] Create changeset
- [wf 2] ✅ 2026-12-19 `/plan-red` Red — acceptance and failing tests, committed · 5 failing: //esp_idf/tests:libs_build_test and 4 examples/hello_esp32 prebuilt tests; bootloader deferred answer written — commit 2
  - [x] Build and baseline healthy (Step 7)
  - [x] Create failing acceptance tests
  - [x] Run acceptance tests (verify they fail)
  - [x] TDD Red — write failing unit/integration tests
  - [x] Tests committed with the changeset
- [wf 3] ✅ 2026-12-19 `/green #glm` Green — implement until every red test passes · 6/6 green @ `644559a` — `//esp_idf/tests:libs_build_test` and the 4 `hello_esp32_pre` tests; root `bazel --nohome_rc build //...` and `test //...` pass; `tests/run_examples.sh hello_esp32` passes in all three modes (10 tests)
  - [x] Milestone 1: `esp_idf/private/libs_build.bzl` — pure function `libs_build_content(chip, flags)` that turns the package's `flags/includes`, `flags/defines`, `flags/c_flags`, `flags/cpp_flags`, `flags/ld_flags`, `flags/ld_scripts`, `flags/ld_libs` into the BUILD content (targets `:idf`, `:ld_scripts`, `:bootloader_bin`, `:sdkconfig`, and the chip copts); `//esp_idf/tests:libs_build_test` passes
  - [x] Milestone 2: `esp_idf/private/libs_repo.bzl` — repo rule `esp_idf_libs_repo(chip, urls, sha256, strip_prefix)`: downloads the package, reads `flags/*`, writes `BUILD.bazel` from `libs.BUILD.tpl` + `libs_build_content`; no hand-written BUILD file
  - [x] Milestone 3: `esp_idf/extensions.bzl` — repos `esp_idf_libs_esp32`, `esp_idf_libs_esp32c3`, `esp_idf_libs_esp32c6`, `esp_idf_libs_esp32h2` from arduino-esp32 release **4.0.0** `<chip>-libs-4.0.0.zip`, each pinned with `sha256` (esp32 `2dd19392…d927` per the moved deferred answer, esp32c6 `de6dea2c783ef4518f7592a5e171ab09195642f1e21782ba71544baf8fb6a37a` — computed from the spike download; esp32c3 and esp32h2 computed here)
  - [x] Milestone 4: the bootloader for the prebuilt path — **fact-corrected in Green:** all four
    4.0.0 packages ship `bin/bootloader_<mode>_<freq>.elf` (the red step verified only a partial
    extraction of esp32c6); take the ELF the package's `sdkconfig` selects (mode/frequency) and
    turn it into its image with `esptool elf2image` — deferred answer
    `docs/deferred-answers/2026-12-19-esp-idf-prebuilt-bootloader-shipped.md`, pick a), which
    supersedes the source-build pick of
    `docs/deferred-answers/2026-12-19-esp-idf-prebuilt-bootloader-source.md`
  - [x] Milestone 5: `esp_idf/private/prebuilt_build.bzl` — `esp_idf_prebuilt_build(name, chip, srcs, libs)`: `cc_binary` linked against `@esp_idf_libs_<chip>//:idf` with `additional_linker_inputs = :ld_scripts`, through `platform_binary` to `//esp_idf/platforms:<chip>`; `gen_esp32part` (IDF's default single-app table) and `esptool elf2image` actions through `idf_python`; returns `EspIdfFirmwareInfo` with `flash_args` from `CHIPS[chip].bootloader_offset`, `0x8000`, `0x10000`
  - [x] Milestone 6: `esp_idf/defs.bzl` — the macro's no-`sdkconfig` branch calls `esp_idf_prebuilt_build` (it replaces n3's "prebuilt path is not available yet" analysis error)
  - [x] Milestone 7: `examples/hello_esp32` — `:hello_esp32_pre` from the same `main/hello.c` (IDF 6 log API: `ESP_LOGI` → `esp_log`)
  - [x] Milestone 8: delete `examples/esp_idf_legacy/` (its history stays in git) **and** `git rm docs/deferred-answers/2026-11-28-esp-idf-generation-idf5-vs-idf6.md` in the same commit — superseded: the code the answer was built into is gone; the commit message says so
  - [x] Acceptance: `//esp_idf/tests:libs_build_test` passes
  - [x] Acceptance: `examples/hello_esp32` `//:hello_esp32_pre_elf_machine_test` passes
  - [x] Acceptance: `examples/hello_esp32` `//:hello_esp32_pre_image_test` passes
  - [x] Acceptance: `examples/hello_esp32` `//:hello_esp32_pre_symbols_test` passes
  - [x] Acceptance: `examples/hello_esp32` `//:boot_test_pre` passes
  - [x] Acceptance: `tests/run_examples.sh hello_esp32` passes (the source-path tests of n3 and n4 stay green beside the new ones)
- [wf 4] ⬜ `/pr-wrap #glm` Wrap — validate, clean up, verification, docs, then open the PR ready ·
  - [ ] Verification executed — result recorded
  - [ ] `docs/features/firmware.md` — prebuilt path section from the PRD (when it applies, what it links, what it cannot do: no managed components, the bootloader source)
  - [ ] `docs/architecture.md` — apply the `### Architecture Update`
  - [ ] `README.md` — the two paths, one API; remove every mention of `examples/esp_idf_legacy`
  - [ ] `AGENTS.md` / `README.md` — no stable doc still names `examples/esp_idf_legacy` as current (history entries stay as they are)
  - [ ] `docs/changelog/2026-12-19-esp-idf-prebuilt-path.md` — write the changelog entry from the PRD
  - [ ] `docs/changesets/2026-12-19-esp-idf-n6-prebuilt-path.md` — write the history entry; carry the superseded deferred answer into it
  - [ ] (optional) `/validate-changes` risk pass — run if the Green row changed n3's source-path code beyond the macro branch

## Initial Discovery

Full codebase exploration that grounded this plan:
[initial-discovery.md](./2026-12-19-esp-idf-n6-prebuilt-path-initial-discovery.md).

State A below is distilled from that file. Do not duplicate grep traces or file dumps here.

## Prerequisites

### Deferred TODOs

*(Scanned `docs/todo/`: empty.)*

### Code Issues

*(Scanned `docs/code-issues/`: empty — nobody has analysed this repo's code yet. The node replaces
the 562-line hand-written `examples/esp_idf_legacy/idf.BUILD` with a generated BUILD file.)*

### Open Deferred Answers

| Record | Verdict | Disposition | Outcome |
|---|---|---|---|
| `docs/deferred-answers/2026-11-28-esp-idf-generation-idf5-vs-idf6.md` | ℹ Answered — superseded here | The record picked the IDF-5 3.3.13 pair for the old example. This node deletes `examples/esp_idf_legacy` (the code the answer was built into) and moves the example to IDF 6.1.1, as the approved design §11.2 says. Superseded is the one deletion that needs no answer: `git rm` the record in the Green commit that deletes the example (Milestone 8) | ✅ **Resolved** — `examples/esp_idf_legacy/` and the record deleted in the Green commit (Milestone 8); `hello_esp32_pre` boots the IDF 6.1.1 prebuilt libs in QEMU |

## Affected Files and Docs

- **Rules**: `esp_idf/private/libs_build.bzl` (new) — `libs_build_content`
  - `esp_idf/private/libs_repo.bzl` (new) — repo rule `esp_idf_libs_repo`
  - `esp_idf/private/libs.BUILD.tpl` (new) — the generated BUILD's fixed part
  - `esp_idf/private/prebuilt_build.bzl` (new) — `esp_idf_prebuilt_build`
  - `esp_idf/extensions.bzl` — four `esp_idf_libs_<chip>` repos
  - `esp_idf/defs.bzl` — the macro's no-`sdkconfig` branch
  - `MODULE.bazel` — `use_repo(esp_idf, "esp_idf_libs_esp32", …)`; `bazel_dep(name = "rules_cc")`
    (design §10 names it; Bazel 9 removed the native cc rules, and the prebuilt path's macro and
    the generated libs BUILD files load `cc_binary`/`cc_import` from `@rules_cc`)
- **Tests**: `esp_idf/private/BUILD.bazel` — `libs_build_test`; `esp_idf/private/libs_build_test.bzl`,
  `esp_idf/private/testdata/flags/*` (fixture flags)
- **Examples**: `examples/hello_esp32/BUILD.bazel` — `:hello_esp32_pre` and its 4 tests;
  `examples/hello_esp32/tests/elf_symbols.sh` (moved from the legacy example)
- **Deleted**: `examples/esp_idf_legacy/` (Green), `docs/deferred-answers/2026-11-28-esp-idf-generation-idf5-vs-idf6.md` (Green, superseded)
- **Docs** (at wrap): `docs/features/firmware.md`, `docs/architecture.md`, `README.md`,
  `docs/changelog/…`, `docs/changesets/…`

## Related Feature Documentation

- PRD: [PRD-2026-12-19-esp-idf-n6-prebuilt-path.md](./PRD-2026-12-19-esp-idf-n6-prebuilt-path.md)
- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md) G4, §5, §11.2
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md) node E6

## Summary

`esp_idf_firmware` without `sdkconfig` builds natively in Bazel: the app is a `cc_binary` on the
chip toolchain, linked against Espressif's prebuilt ESP-IDF v6.1.1 libraries from arduino-esp32
4.0.0. A repo rule generates each package's BUILD file from its `flags/*`. The legacy IDF-5 example
is replaced by `hello_esp32_pre` in `examples/hello_esp32`.

## Background

Design goal G4: pre-download what is available, compile the rest. The source path (n3) runs the
real IDF build in one ~60 s action. The prebuilt path is fast and incremental, which is what most
apps without a custom `sdkconfig` want. `examples/esp_idf_legacy` already proved the method on
IDF 5.5 with a hand-written 562-line `idf.BUILD`; this node makes it a rule for all four chips and
moves it to IDF 6.1.1 (design §11.2), with the IDF 6 log API (`esp_log`, not `esp_log_write`).

## Scope

- **Rules**: generated libs repos for 4 chips; `esp_idf_prebuilt_build`; the macro's no-`sdkconfig` branch
- **Examples**: `hello_esp32_pre` in `examples/hello_esp32`; `examples/esp_idf_legacy` deleted
- **Records**: the IDF5-vs-IDF6 deferred answer deleted as superseded
- **Testing**: a unit test of the BUILD generator; ELF, image, symbol and QEMU boot tests of `hello_esp32_pre`
- **Docs**: `docs/features/firmware.md` prebuilt section at wrap

## Technical Changes

### State A (Current)

When this node's Green runs (n2, n3, n4 green):

- n2: chip toolchains (`CHIPS`, `//esp_idf/platforms:<chip>`, gcc `esp-15.2.0_20251204`),
  `//esp_idf/private:idf_python` with esptool from the lock.
- n3: `esp_idf_firmware` with `sdkconfig` → source path → `EspIdfFirmwareInfo`. Without `sdkconfig`
  the macro fails at analysis with "the prebuilt path (no sdkconfig) is not available yet".
  `esp_idf` extension with `@esp_idf_src` (IDF v6.1.1, which holds
  `components/partition_table/gen_esp32part.py` and `partitions_singleapp.csv`).
  `examples/hello_esp32` has `:hello_esp32_src` and its tests.
- n4: `esp_idf_qemu_test` boots a firmware in QEMU built from source; `examples/hello_esp32:boot_test`.
- `examples/esp_idf_legacy`: IDF 5.5.6 (`esp32-libs-3.3.13`, gcc 14.4), hand-written `idf.BUILD`,
  3 tests green.
- Package facts (verified on `esp32c6-libs-4.0.0.zip`, sha256 `de6dea2c…a37a`): top dir
  `<chip>-libs/`; `include/`, `lib/*.a` (174 archives on c6), `ld/*.ld`, `flags/{includes,defines,c_flags,cpp_flags,S_flags,ld_flags,ld_scripts,ld_libs}`,
  `sdkconfig`, `versions.txt`, `qio_qspi/{libspi_flash.a,include/sdkconfig.h}`. **No bootloader
  binary or ELF.** `esp32c6-libs-4.0.0` sets `CONFIG_ZB_ENABLED=y`, `CONFIG_ZB_ZED=y`.

### State B (Target)

- `esp_idf_firmware(name, chip, srcs)` with no `sdkconfig` builds `EspIdfFirmwareInfo` natively:
  ELF, app `.bin` (esptool `elf2image`), bootloader `.bin`, partition table `.bin`
  (`gen_esp32part` of IDF's default single-app table), `flash_args` at
  `CHIPS[chip].bootloader_offset` / `0x8000` / `0x10000`.
- Repos `@esp_idf_libs_<chip>` for esp32, esp32c3, esp32c6, esp32h2, each pinned with `sha256`,
  with a BUILD file generated from the package's `flags/*`.
- `examples/hello_esp32` builds `:hello_esp32_src` and `:hello_esp32_pre` from one `main/hello.c`;
  both boot in QEMU. The shipped packages compile INFO logs out (their sdkconfig levels are 1),
  so the prebuilt path's UART shows the app's ERROR-level line only — see
  `docs/deferred-answers/2026-12-19-esp-idf-prebuilt-uart-log-level.md`.
- `examples/esp_idf_legacy` and its deferred answer are gone.

### Delta (What's Changing)

#### `esp_idf/private/libs_build.bzl`
- **API**: `libs_build_content(chip, flags)` — `flags` is a dict file name → content. Pure, so a
  unit test drives it with fixture strings.
- **Implementation**: includes (`-iwithprefixbefore` dirs, dropping dirs the package does not ship),
  defines (quoted defines escaped as copts, as `idf.BUILD` does), compile flags split into copts /
  cxxopts, `-T` scripts, `-u`/`--wrap` link flags, the archive list in `ld_libs` order.

#### `esp_idf/private/libs_repo.bzl`, `esp_idf/private/libs.BUILD.tpl`
- **API**: repo rule `esp_idf_libs_repo`. Reads `flags/*` after download and writes the BUILD file.

#### `esp_idf/private/prebuilt_build.bzl`
- **API**: `esp_idf_prebuilt_build(name, chip, srcs, …)` → `EspIdfFirmwareInfo` + `DefaultInfo`.
- **Implementation**: `cc_binary` + `platform_binary`; `elf2image` and `gen_esp32part` run through
  `idf_python`; the bootloader per *Bootloader source*.

#### `esp_idf/extensions.bzl`, `MODULE.bazel`
- Four `esp_idf_libs_repo` calls; `use_repo` of the four repos in the module's own `MODULE.bazel`.

#### `esp_idf/defs.bzl`
- The no-`sdkconfig` branch calls `esp_idf_prebuilt_build` instead of failing.

#### `examples/hello_esp32/`
- `:hello_esp32_pre` and its tests. `tests/elf_symbols.sh` moves here from the legacy example.

#### `examples/esp_idf_legacy/`
- Deleted in Green.

### Architecture Update

- **Doc:** `docs/architecture.md` — section "Two build paths"
- **Update:** the prebuilt path: `esp_idf_libs_repo` generates each package's BUILD from
  `flags/*`; the app is a native `cc_binary` on the chip toolchain; image, partition table and
  bootloader come from Bazel actions; both paths return `EspIdfFirmwareInfo`, so flash, monitor
  and QEMU do not know which path built the firmware.

## Verification

**Method:** V1, fail→pass — the tests below.
**Command:** `bazel test //esp_idf/tests:libs_build_test` in the root; `tests/run_examples.sh hello_esp32`.
**Before:** recorded 2026-12-19, commit 2. Baseline on this branch before the red step: root
`bazel build //...` passes; the tests n2–n5 own fail for their own reasons (inherited).

- `bazel test //esp_idf/tests:libs_build_test --test_output=errors` (`esp_idf/tests/libs_build_test.bzl:17`) →
  `the BUILD content lacks "name = \"idf\""` (and every other part: the `libs_build_content` stub returns `""`).
- `cd examples/hello_esp32 && bazel test //:hello_esp32_pre_elf_machine_test //:hello_esp32_pre_image_test //:hello_esp32_pre_symbols_test //:boot_test_pre`
  (`examples/hello_esp32/BUILD.bazel:125` on) → `Executed 4 out of 4 tests: 4 fail locally.`
  (the `esp_idf_prebuilt_firmware` stub writes empty placeholders):
  - `hello_esp32_pre_elf_machine_test` — `not an ELF file: ./hello_esp32_pre.elf (magic )`
  - `hello_esp32_pre_image_test` — `offset 0 is past the end of ./hello_esp32_pre.bin (0 bytes)`
  - `hello_esp32_pre_symbols_test` — `not an ELF file: ./hello_esp32_pre.elf`
  - `boot_test_pre` — `esp_idf_qemu_test: not implemented (TODO(pr-4))` (inherited until n4 is green; then the empty images fail it)
- Edge cases in `libs_build_test`: quoted defines keep their quotes; C and C++ flags stay apart;
  `-u` becomes `-Wl,-u,<sym>`; the archives keep the `ld_libs` order.
- `bazel build //...` in the root passes with the stubs; the four `@esp_idf_libs_<chip>` repos are placeholders (no download yet).
**After:** all pass; the source-path tests of `examples/hello_esp32` stay green.

## Testing Plan

### Testing Strategy

**The PR's tests**: `bazel test //esp_idf/...` (the touched root packages) and
`tests/run_examples.sh hello_esp32` (the example this node changes). Shared rule code changes
(`esp_idf/defs.bzl`), so the example that exercises both branches of the macro is the one named.

**Primary test approach:** a unit test for the BUILD generator (fast, all chips' flag shapes), and
the example workspace for the real link against a real package.

### Testing Options Analysis

#### Option 1: Unit test of the generator + example workspace (chosen)
**Test level**: Root-module test (skylib `unittest`) + Example workspace
**Scope**: flag parsing and target generation; a real link of `hello_esp32_pre` on esp32; image
format; symbols of the IDF 6 API; QEMU boot.
**Assertions**:
- `libs_build_test`: fixture `flags/*` → the BUILD content has `cc_library(name = "idf")` with the
  fixture includes in order, the escaped quoted define, every `ld_libs` archive in order, the `-T`
  scripts in `:ld_scripts`, and a missing include dir dropped;
- `hello_esp32_pre_elf_machine_test`: e_machine 94;
- `hello_esp32_pre_image_test`: `esp_image.sh <app_bin> esp32`;
- `hello_esp32_pre_symbols_test`: `app_main`, `call_start_cpu0`, `esp_log` defined;
- `boot_test_pre`: UART shows `Hello from bazel_esp_idf` (the shipped bootloader banner and
  startup logs are compiled out; see the UART deferred answer).
**Implementation location**: `esp_idf/private/BUILD.bazel`, `examples/hello_esp32/BUILD.bazel`

#### Option 2: A test per chip for the prebuilt path here
**Trade-offs**: esp32c3 is n7's and esp32c6 is n9's example; this node proves the generic machinery
on esp32 and the generator on fixtures. The other chips' repos are pinned here and exercised there.

### Testing Principles Applied

- Strong assertions: e_machine, the image checksum, real symbol definitions, the UART text.
- Hermetic: the package comes from a pinned `http` download; the tools from `idf_python`.

## Acceptance Tests

- **Root-module test**: `//esp_idf/tests:libs_build_test` — the generated BUILD content from fixture `flags/*`
- **Example**: `examples/hello_esp32` `//:hello_esp32_pre_elf_machine_test` — e_machine 94
- **Example**: `examples/hello_esp32` `//:hello_esp32_pre_image_test` — a valid esp32 app image
- **Example**: `examples/hello_esp32` `//:hello_esp32_pre_symbols_test` — `app_main`, `call_start_cpu0`, `esp_log`
- **Example**: `examples/hello_esp32` `//:boot_test_pre` — boots in QEMU and prints the app's line
  (the shipped bootloader and libs compile INFO logs out — UART deferred answer)

## Technical Debt & Production Readiness

- The default single-app partition table only; custom tables are n8's `partitions`.
- Managed components are not supported on this path (design §6); n8 adds the analysis error.
- The packages are large (174 archives on c6); the download is cached by the repository cache.

## Decisions & Trade-offs

- **Red step (pass 2), decided without review:** the bootloader source is decided as a deferred
  answer now, not by Green: `docs/deferred-answers/2026-12-19-esp-idf-prebuilt-bootloader-source.md`
  picks a) (build IDF's bootloader subproject from `@esp_idf_src`, no new archive). The unit test is
  `//esp_idf/tests:libs_build_test`, not `//esp_idf/private:…`: `esp_idf/private` is loaded by
  consumers, and the test loads `bazel_skylib`, a dev dependency of the root. It fixes the generated
  names: include dirs as `include/<dir>`, archives as `lib/lib<name>.a`, scripts as `ld/<script>`,
  `-u <sym>` as `-Wl,-u,<sym>`. The `<chip>-libs` repos are placeholders in the extension
  (`TODO(pr-6)`, with the esp32c6 sha256 recorded); `tests/elf_symbols.sh` is copied into
  `examples/hello_esp32` now, and the legacy example stays until Green deletes it.
- **Complexity 5 kept as one node.** The generator, the repos, the build rule and the migration
  only prove anything together (`hello_esp32_pre` boots). Splitting the migration off would leave a
  node that deletes an example with no replacement proven. The boundary is the build path itself.
- **Generated BUILD, not hand-written.** The old `idf.BUILD` was 562 lines for one chip and one
  package version. A generator over `flags/*` covers four chips and makes a version bump a pin
  change (design §10: the chip table is data).
- **Bootloader source** — the plan says "bootloader from the libs package", but the 4.0.0 packages
  ship no bootloader (verified on esp32c6). Green picks between: (a) **recommended** — build the
  IDF bootloader subproject from `@esp_idf_src` once per chip with the source-path machinery of n3
  and the package's `sdkconfig` (no new archive; the bootloader is small and cached); (b) another
  pinned Espressif artifact that ships `bootloader_*.elf` — a new external archive, which `AGENTS.md`
  reserves for the developer (⛔ halt if chosen). **Picked a)** in the red step, under `#yolo`:
  `docs/deferred-answers/2026-12-19-esp-idf-prebuilt-bootloader-source.md`.
- **The partition table and `gen_esp32part`** come from `@esp_idf_src`
  (`components/partition_table/partitions_singleapp.csv`, `gen_esp32part.py`) rather than a vendored
  copy, so one pinned IDF source is the only origin.
- **The legacy example is deleted, not kept beside the new one.** Two esp32 prebuilt examples on two
  IDF generations would double the CI cost and keep an IDF-5 package pinned for no user.

## Inherited Dependencies — do not implement here

| Symbol / module | Owned by | State during this PR's green | What this PR does |
|---|---|---|---|
| `CHIPS` (`esp_idf/chips.bzl`), `//esp_idf/platforms:<chip>`, the chip gcc toolchains | n2 | green (wave 2) | reads `bootloader_offset`, `libs_package`; links on the chip platform |
| `//esp_idf/private:idf_python` | n2 | green | runs `esptool elf2image` and `gen_esp32part` |
| `esp_idf_firmware` macro, `EspIdfFirmwareInfo`, `esp_idf` extension, `@esp_idf_src` | n3 | green (wave 3) | fills the macro's no-`sdkconfig` branch; adds repos to the extension; returns the provider |
| `esp_idf_qemu_test` | n4 | green (wave 4) | `boot_test_pre` uses it unchanged |
| `.flash` / `.monitor` targets | n5 | green or stub | untouched; they work on `hello_esp32_pre` because they read only the provider |

**Greenable independently?** no — needs n2, n3 and n4 green first (why: the macro, the provider and
`@esp_idf_src` are n3's; `boot_test_pre` needs n4's QEMU).

## Deferred Answers

| Record | Kind | Question | Asker's pick | Supervisor | Decision | Built on it |
|---|---|---|---|---|---|---|
| `docs/deferred-answers/2026-12-19-esp-idf-prebuilt-bootloader-source.md` | Technical | Where does the prebuilt path get its bootloader, now that the libs packages ship none? | a) build IDF's bootloader subproject from `@esp_idf_src` | — | a) | Milestone 4; `TODO(pr-6)` in `esp_idf/private/prebuilt_build.bzl` |
| `docs/deferred-answers/2026-12-19-esp-idf-prebuilt-bootloader-shipped.md` | Technical | Green re-verified the premise: all four 4.0.0 packages **do** ship `bin/bootloader_<mode>_<freq>.elf` — use them instead of building from `@esp_idf_src`? | a) use the shipped bootloader, as its esptool image | — | a) — supersedes the record above for the bootloader source | Milestone 4 |
| `docs/deferred-answers/2026-12-19-esp-idf-prebuilt-uart-log-level.md` | Product | The shipped packages compile out INFO logs (sdkconfig levels 1) — the red step's three expected UART lines are unreachable; what does `boot_test_pre` expect and what does `hello.c` log? | a) `hello.c` logs at ERROR; `boot_test_pre` expects the app's own line | — | a) | Milestone 7; `boot_test_pre` in `examples/hello_esp32/BUILD.bazel` |

## Stack Context

**Stack**: bazel_esp_idf · slug **`#esp-idf`** — this PR is **6 of 10** · [#7](https://github.com/mantasindrasius/bazel-esp-idf/pull/7)
**Branch**: `pr-6-esp-idf` · **Base**: `pr-5-esp-idf`
**Base during Green (supervisor decision, 2026-12-19):** while the branch line is being rewritten
by concurrent agents, this branch sits on `origin/pr-4-esp-idf`, **not** `pr-5-esp-idf` — its two
own commits were rebased onto the pr-4 tip (`git rebase --onto origin/pr-4-esp-idf c5a530a~2`,
force-pushed with lease). The end-of-stack cascade restores the pr-5 base afterwards.
**Successor**: `pr-7-esp-idf`. This PR's own GitHub URL is recorded here after submit.
**Kind**: feature · behaviour-adds — the `Type` from the header
**Workflow**: preset `feature` · planned by `/plan-red` · pass-2 = stubs for the owned surface + failing tests — the rows themselves are this changeset's `## Workflow`

Why the boundary falls here: the second build path behind the one API; everything that is specific
to the prebuilt packages, and nothing that the source path or the consumers of
`EspIdfFirmwareInfo` must change.

### Owned API surface

- `esp_idf/private/libs_build.bzl`: `libs_build_content`
- `esp_idf/private/libs_repo.bzl`: `esp_idf_libs_repo`; `esp_idf/private/libs.BUILD.tpl`
- `esp_idf/private/prebuilt_build.bzl`: `esp_idf_prebuilt_build`
- Repos `@esp_idf_libs_esp32`, `@esp_idf_libs_esp32c3`, `@esp_idf_libs_esp32c6`, `@esp_idf_libs_esp32h2` (targets `:idf`, `:ld_scripts`, `:bootloader_bin`, `:sdkconfig`)
- The `esp_idf_firmware` macro's no-`sdkconfig` branch
- `examples/hello_esp32` `:hello_esp32_pre`; the deletion of `examples/esp_idf_legacy`

### Green wave

**Wave:** 5 of 8
**Node:** n6
**Concurrent with:** n7
**Blocks:** n7 (`hello_esp32c3_pre` and its `boot_test_pre` need the prebuilt path), n8 (`esp_idf_component` on the prebuilt path is a `cc_library` linked by this rule)

Real dependency edges, as opposed to the branch line:

    n1 → n2    n2 → n3, n6    n3 → n4, n5, n6    n4 → n6, n7    n6 → n7, n8    n8 → n9    n1…n9 → n10

### Greenable independently?

**no — blocked by n2, n3 and n4** (`pr-2-esp-idf`, `pr-3-esp-idf`, `pr-4-esp-idf`): the
`hello_esp32_pre_*` tests need n2's chip toolchain and `idf_python` and n3's macro and provider;
`boot_test_pre` drives n4's `esp_idf_qemu_test`. A test still red for that reason is
blocked-on-n<j>, not a failure.

### Trunk-merge safety

**When this PR merges alone:** the root build works (`bazel build //...`, `bazel test //esp_idf/...`)
and every example stays green (`tests/run_examples.sh hello_esp32`). `examples/esp_idf_legacy` is
deleted in the same PR that adds and proves `hello_esp32_pre`, so `main` never has fewer passing
prebuilt-path tests than before. Until Green, the legacy example is untouched and stays green.

## References

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md) node E6
- PRD: [PRD-2026-12-19-esp-idf-n6-prebuilt-path.md](./PRD-2026-12-19-esp-idf-n6-prebuilt-path.md)
