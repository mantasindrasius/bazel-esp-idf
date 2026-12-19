# Changeset: `esp_idf_firmware` source path — ESP-IDF v6.1.1 built from source for esp32

**Date**: 2026-12-19
**Status**: 🚧 In Progress
**Type**: Feature
**Behaviour**: adds
**Complexity**: 5 — a new public rule API (`esp_idf_firmware`, `EspIdfFirmwareInfo`), a new module extension (`esp_idf`, repo `esp_idf_src`), `rules_foreign_cc` in the host configuration with a cross toolchain bundle, a new example workspace, and two CI checks (Review Focus 3, 4)

## Workflow

- [wf 1] ✅ 2026-12-19 `/plan-red` Plan — PRD, changeset, initial discovery · PRD + this file @ `5de9055`
  - [x] Record initial discovery
  - [x] Cross-check docs/todo/ and docs/code-issues/
  - [x] Create/update PRD documentation
  - [x] Create changeset
- [wf 2] ✅ 2026-12-19 `/plan-red` Red — acceptance and failing tests, committed · 9 failing: 2 root tests, 5 in examples/hello_esp32, 2 CI scripts (Review Focus 1, 3, 4) — commit 2
  - [x] Build and baseline healthy (Step 7)
  - [x] Create failing acceptance tests
  - [x] Run acceptance tests (verify they fail)
  - [x] TDD Red — write failing unit/integration tests
  - [x] Tests committed with the changeset
- [wf 3] ⬜ `/green #glm` Green — implement until every red test passes ·
  - [ ] Milestone 1: `esp_idf/extensions.bzl` — extension `esp_idf` creates `esp_idf_src` from `https://github.com/espressif/esp-idf/releases/download/v6.1.1/esp-idf-v6.1.1.zip` (sha256 `07572e75dd4ea96aea493af1614f3314ea90c5e205259b485d2c809e8d45986d`); `@esp_idf_src//:all` excludes `.git`, `docs`, `examples`, `**/test_apps`; root `MODULE.bazel` `use_repo(esp_idf, "esp_idf_src")`
  - [ ] Milestone 2: `esp_idf/private/toolchain_bundle.bzl` — `esp_idf_toolchain_bundle(chip)`: outgoing transition to `//esp_idf/platforms:<chip>`, resolves `@bazel_tools//tools/cpp:toolchain_type`, returns `DefaultInfo(files = all_files)` and `EspIdfToolchainBundleInfo(bin_dir, tool_prefix)`; `bin_dir` is exec-root-relative and comes from the toolchain, never from an `external/<repo>` string
  - [ ] Milestone 3: `esp_idf/private/project.bzl` — `esp_idf_project_tree` TreeArtifact: top `CMakeLists.txt` (`include($ENV{IDF_PATH}/tools/cmake/project.cmake)`, `project(<name>)`), `main/` with the `srcs` and a generated `idf_component_register`, `sdkconfig.defaults` with `CONFIG_APP_REPRODUCIBLE_BUILD=y` and `CONFIG_IDF_TARGET="<chip>"` appended
  - [ ] Milestone 4: `esp_idf/private/sdkconfig_target_check.sh` wired before the CMake action — the build fails when the project sdkconfig's `CONFIG_IDF_TARGET` is not `chip`; the message names both values (Review Focus 1)
  - [ ] Milestone 5: `esp_idf/private/source_build.bzl` — `esp_idf_source_build` wraps `rules_foreign_cc` `cmake()` in the host configuration: `generate_crosstool_file = False`, `-GNinja`, `install = False`; cache entries `IDF_TARGET`, `PYTHON` (`idf_python`), `PYTHON_DEPS_CHECKED=1`; cleared `CMAKE_AR`, `CMAKE_RANLIB`, `CMAKE_{C,CXX,ASM}_FLAGS`, `CMAKE_{EXE,SHARED,MODULE}_LINKER_FLAGS`; env `IDF_PATH` (from a Label), `IDF_COMPONENT_MANAGER=0`, `IDF_SKIP_CHECK_SUBMODULES=1`, `IDF_VER=v6.1.1`, `PATH` = git shim dir (a `git` that exits 1, first) + ninja dir + bundle `bin_dir` + `/usr/bin:/bin`; `postfix_script` copies `<name>.elf`, `<name>.bin`, `bootloader/bootloader.bin`, `partition_table/partition-table.bin`, `flasher_args.json` from `$$BUILD_TMPDIR`
  - [ ] Milestone 6: `esp_idf_firmware_info` rule — reads `flasher_args.json` with an `idf_python` action into `flash_args.json` (integer offsets) and returns `EspIdfFirmwareInfo`
  - [ ] Milestone 7: `esp_idf/defs.bzl` `esp_idf_firmware` — with `sdkconfig` → the source path; without → analysis-time error that names the missing `sdkconfig` and says the prebuilt path is not available yet
  - [ ] Milestone 8: `examples/hello_esp32/` — `main/hello.c` (`ESP_LOGI(TAG, "Hello from bazel_esp_idf")`), `sdkconfig.defaults`, `:hello_esp32_src`
  - [ ] Milestone 9: CI steps in `.github/workflows/ci.yml` for `tests/source_build_stripped_path.sh` (Review Focus 3) and `tests/source_build_rebuild_scope.sh` (Review Focus 4) on `examples/hello_esp32`
  - [ ] Acceptance: `//esp_idf/private:sdkconfig_target_check_test` passes
  - [ ] Acceptance: `//esp_idf/private:flash_args_test` passes
  - [ ] Acceptance: `examples/hello_esp32` `//:hello_esp32_src_elf_machine_test` passes
  - [ ] Acceptance: `examples/hello_esp32` `//:hello_esp32_src_image_test` passes
  - [ ] Acceptance: `examples/hello_esp32` `//:hello_esp32_src_partition_table_test` passes
  - [ ] Acceptance: `examples/hello_esp32` `//:hello_esp32_src_flash_args_test` passes
  - [ ] Acceptance: `examples/hello_esp32` `//:hello_esp32_src_no_host_paths_test` passes
  - [ ] Acceptance: `tests/source_build_stripped_path.sh` passes locally and in CI
  - [ ] Acceptance: `tests/source_build_rebuild_scope.sh` passes locally and in CI
- [wf 4] ⬜ `/pr-wrap #glm` Wrap — validate, clean up, verification, docs, then open the PR ready ·
  - [ ] Verification executed — result recorded
  - [ ] `docs/features/firmware.md` — create it from the PRD: `esp_idf_firmware` with `sdkconfig`, its outputs, `EspIdfFirmwareInfo`
  - [ ] `docs/architecture.md` — apply the `### Architecture Update`
  - [ ] `README.md` — a minimal `esp_idf_firmware` example
  - [ ] `docs/changelog/2026-12-19-esp-idf-source-path.md` — the PRD's changelog entry
  - [ ] `docs/changesets/2026-12-19-esp-idf-n3-source-path.md` — the history entry
  - [ ] (optional) `/validate-changes` risk pass — run if the Green row touched files outside `## Affected Files and Docs`

## Initial Discovery

Full codebase exploration that grounded this plan:
[initial-discovery.md](./2026-12-19-esp-idf-n3-source-path-initial-discovery.md).

State A below is distilled from that file. Do not duplicate grep traces or file dumps here.

## Prerequisites

### Deferred TODOs

*(Scanned `docs/todo/`: empty.)*

### Code Issues

*(Scanned `docs/code-issues/`: empty — the rule code this node adds is new.)*

## Affected Files and Docs

- **Rules**: `esp_idf/defs.bzl`, `esp_idf/extensions.bzl`, `esp_idf/private/providers.bzl`,
  `esp_idf/private/toolchain_bundle.bzl`, `esp_idf/private/project.bzl`,
  `esp_idf/private/source_build.bzl`, `esp_idf/private/sdkconfig_target_check.sh`,
  `esp_idf/private/flash_args.py`, `esp_idf/private/BUILD.bazel` (new or extended)
- **Root module**: `MODULE.bazel` — `use_extension(esp_idf)`, `use_repo(esp_idf, "esp_idf_src")`
- **Checks**: `tests/checks/esp_image.sh`, `tests/checks/BUILD.bazel` (new, copied and extended)
- **Tests**: `esp_idf/private/sdkconfig_target_check_test.sh`, `esp_idf/private/flash_args_test.sh` + fixtures; `tests/source_build_stripped_path.sh`, `tests/source_build_rebuild_scope.sh`
- **Examples**: `examples/hello_esp32/` (new)
- **CI**: `.github/workflows/ci.yml` — Review Focus 3 and 4 steps
- **Docs** (at wrap): `docs/features/firmware.md` (new), `docs/architecture.md`, `README.md`, history entries

## Related Feature Documentation

- PRD: [PRD-2026-12-19-esp-idf-n3-source-path.md](./PRD-2026-12-19-esp-idf-n3-source-path.md)
- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md) §5, §6, §7
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md) node E3, Review Focus 1, 3, 4

## Summary

`esp_idf_firmware(name, chip, srcs, sdkconfig)` with `sdkconfig` set runs the real ESP-IDF v6.1.1
CMake build in one `rules_foreign_cc` action and returns `EspIdfFirmwareInfo` (ELF, app `.bin`,
bootloader, partition table, flash offsets). The first chip is esp32; the build is hermetic (no
host git, Python, cmake, ninja or compiler).

## Background

The design picked approach C: the real IDF build, one opaque action (§4). The spike proved it for
`hello_world` on esp32 (§12), with facts the rule must keep (§7). This node turns the spike into a
module rule: Labels instead of `external/<repo>` paths, a pinned IDF archive instead of a local
checkout, git hidden, the IDF version explicit.

## Scope

- **Rules**: `esp_idf_firmware` (source path), `EspIdfFirmwareInfo`, `esp_idf_toolchain_bundle`, `esp_idf_project_tree`, `esp_idf_source_build`, the sdkconfig target check
- **Extension**: `esp_idf` → `@esp_idf_src`
- **Checks**: `tests/checks/esp_image.sh` with esp32, esp32c3, esp32c6, esp32h2
- **Examples**: `examples/hello_esp32` `:hello_esp32_src`
- **Testing**: 2 root tests, 5 example tests, 2 CI scripts (Review Focus 1, 3, 4)
- **Docs**: `docs/features/firmware.md`, `docs/architecture.md`, `README.md` at wrap

## Technical Changes

### State A (Current)

- After n2's Green: `bazel_esp_idf` declares the chip gcc and zig host toolchains, `CHIPS`,
  `//esp_idf/platforms:<chip>`, `//esp_idf/private:idf_python` with the `idf_pip` hub, and the
  `rules_foreign_cc` tools (cmake 4.0.7, ninja 1.12.1 binaries, noop make/m4/pkgconfig).
- No firmware rule, no IDF source, no `tests/checks/` in this repo (examples use
  `@bazel_cc_hermetic//tests/checks`).

### State B (Target)

- `esp_idf_firmware(name, chip, srcs, sdkconfig)` (macro) expands to:
  `esp_idf_toolchain_bundle` → `esp_idf_project_tree` → the sdkconfig target check →
  `esp_idf_source_build` (`cmake()`) → `esp_idf_firmware_info` (`:<name>`, provides
  `EspIdfFirmwareInfo`; `DefaultInfo` = the `.bin` files) and `:<name>.elf`.
- `EspIdfFirmwareInfo(chip: str, elf: File, app_bin: File, bootloader_bin: File,
  partition_table_bin: File, flash_args: dict[int → File])`.
- `EspIdfToolchainBundleInfo(bin_dir: str, tool_prefix: str)`.
- The CMake action:
  - runs in the host configuration — `rules_foreign_cc` 0.17.0 fails for an xtensa or riscv32
    target platform ("target_arch is unknown");
  - gets the chip compiler only through the bundle's `bin_dir` on `PATH`; IDF's
    `toolchain-<chip>.cmake` picks `xtensa-esp32-elf-gcc` by name;
  - clears the host values `rules_foreign_cc` fills in (zig `-target x86_64-linux-gnu…` flags,
    `CMAKE_AR`), which break the xtensa compiler;
  - has ninja on `PATH` (IDF's bootloader is an ExternalProject and finds ninja only by `PATH`);
  - has no host git: a `git` shim that exits 1 comes first on `PATH` (in the spike IDF found
    `/usr/bin/git`), and `IDF_VER=v6.1.1` is set;
  - copies outputs with a `postfix_script` that uses `$$BUILD_TMPDIR` (no trailing `$$`).
- `@esp_idf_src//:all` — the pinned v6.1.1 zip.
- An sdkconfig that names another target fails the build; the message names both values.
- `esp_idf_firmware` without `sdkconfig` fails at analysis with a clear message (n6 adds the
  prebuilt path).

### Delta (What's Changing)

#### `esp_idf/defs.bzl`
- **API**: public macro `esp_idf_firmware`.

#### `esp_idf/private/providers.bzl`
- **API**: `EspIdfFirmwareInfo`, `EspIdfToolchainBundleInfo`.

#### `esp_idf/private/toolchain_bundle.bzl`, `project.bzl`, `source_build.bzl`
- **Implementation**: State B, one file per stage.

#### `esp_idf/private/sdkconfig_target_check.sh`, `flash_args.py`
- **Implementation**: the target check (Review Focus 1); `flasher_args.json` → `flash_args.json`.

#### `esp_idf/extensions.bzl`, `MODULE.bazel`
- **API**: extension `esp_idf`, repo `esp_idf_src`.

#### `tests/checks/esp_image.sh`
- Copied from `bazel_cc_hermetic@c924475`; chips `esp32|esp32c3|esp32c6|esp32h2` have the 16-byte
  extended header, `esp8266` none.

#### `examples/hello_esp32/`
- New consumer workspace (`bazel_dep(bazel_esp_idf)` + `local_path_override("../..")`, its own
  `git_override(bazel_cc_hermetic)`), `:hello_esp32_src` and 5 tests.

#### `tests/source_build_stripped_path.sh`, `tests/source_build_rebuild_scope.sh`
- CI-run scripts for Review Focus 3 and 4 (a Bazel test cannot see its own action cache or change
  the host `PATH`).

### Architecture Update

- **Doc:** `docs/architecture.md` — new section "Source path"
- **Update:** the macro's 5 stages; why the CMake action runs in the host configuration; how the
  chip compiler reaches it (toolchain bundle → `PATH`); what the action's environment contains and
  hides (git); `EspIdfFirmwareInfo` as the one contract that flash, QEMU and parity read.

## Verification

**Method:** V1 fail→pass — 2 root tests, 5 example tests, 2 CI scripts.
**Command:** `bazel test //esp_idf/...` in the root; `tests/run_examples.sh hello_esp32`;
`tests/source_build_stripped_path.sh` and `tests/source_build_rebuild_scope.sh`.
**Before:** recorded 2026-12-19, commit 2. Baseline on this branch before the red step: root
`bazel build //...` passes; the 3 root tests n2 owns fail for n2's reasons (inherited).

- `bazel test //esp_idf/private:sdkconfig_target_check_test //esp_idf/private:flash_args_test --test_output=errors` → 2 fail:
  - `sdkconfig_target_check_test` (`esp_idf/private/sdkconfig_target_check_test.sh:12`) — `FAIL: the mismatch message does not name the sdkconfig target esp32c3: sdkconfig_target_check: not implemented (TODO(pr-3))`
  - `flash_args_test` (`esp_idf/private/flash_args_test.sh:8`) — `FAIL: flash_args.py exited non-zero`; today the `idf_python` stub (n2) fails first, after n2's Green row the `flash_args.py` stub (`TODO(pr-3)`) does.
- `cd examples/hello_esp32 && bazel test //... --test_output=errors` → `Executed 5 out of 5 tests: 5 fail locally.`
  (the `esp_idf_firmware_info` stub writes empty placeholder files):
  - `hello_esp32_src_elf_machine_test` (`examples/hello_esp32/BUILD.bazel:31`) — `not an ELF file: ./hello_esp32_src.elf (magic '')`
  - `hello_esp32_src_image_test` — `offset 0 is past the end of ./hello_esp32_src.bin (0 bytes)`
  - `hello_esp32_src_partition_table_test` — `FAIL: gen_esp32part could not decode ./hello_esp32_src.partition-table.bin: idf_python: not implemented (TODO(pr-2))`
  - `hello_esp32_src_flash_args_test` — `FAIL: ./hello_esp32_src.flash_args.json is empty`
  - `hello_esp32_src_no_host_paths_test` — `not an ELF file: ./hello_esp32_src.elf (magic '')`
- `BAZEL_STARTUP_OPTS=--nohome_rc tests/source_build_stripped_path.sh` (Review Focus 3) → `FAIL: an image is empty:` (the 3 placeholder `.bin` files)
- `BAZEL_STARTUP_OPTS=--nohome_rc tests/source_build_rebuild_scope.sh` (Review Focus 4) → `FAIL: the CMake action did not run again after editing main/hello.c` (no CMake action yet)
- `bazel build //...` in the root and analysis of `examples/hello_esp32` pass with the stubs.
**After:** all pass; `tests/run_examples.sh esp_idf_legacy` and `toolchains` still pass.

## Testing Plan

### Testing Strategy

**The PR's tests**: `bazel test //esp_idf/...`; `tests/run_examples.sh hello_esp32` (new). Shared
rule code is new, so no other example exercises it; `toolchains` is re-run because the module's
`MODULE.bazel` changes.

**Primary test approach:** an example workspace that builds real firmware and checks the bytes;
root tests for the two pure tools (target check, flash-args converter).

**Stubs in pass 2.** `esp_idf_firmware` with `sdkconfig` creates placeholder targets that return
`EspIdfFirmwareInfo` with empty files; the bundle, project-tree and source-build rules return
placeholders; the check and converter scripts exit 1 with "not implemented (TODO(pr-3))";
`esp_idf_src` is a stub repo with an empty `:all`. Root `bazel build //...` stays green on stubs.

### Testing Options Analysis

#### Option 1: Example workspace + root tool tests + CI scripts (chosen)
**Test level**: Example workspace, root-module tests, CI scripts
**Scope**: the real IDF build for esp32; the target mismatch error; a stripped host `PATH`; action
re-run scope.
**Assertions**:
- e_machine 94; `esp_image.sh <app_bin> esp32` passes (magic, segments, checksum, sha256)
- partition table has 3 entries (`gen_esp32part` via `idf_python`)
- `flash_args` keys `0x1000`, `0x8000`, `0x10000`
- the ELF has no `/home/`, no `/Users/`, no sandbox path
- mismatch `esp32c3` vs `chip = "esp32"` → exit ≠ 0, message names both; match → 0; no
  `CONFIG_IDF_TARGET` → 0
- stripped `PATH` (`env -i PATH=/usr/bin:/bin`, git moved away): same `.bin` sha256 as the normal
  build, and the `.bin` is a valid ESP image
- touch an unrelated file → `--explain` shows no CMake action; touch `main/hello.c` → it runs

#### Option 2: An analysis test for the target mismatch
**Trade-offs**: file contents are not readable at analysis; the check must be an action. Rejected.

### Testing Principles Applied

- Hermetic: no host git, Python, cmake, ninja or compiler; proven by the stripped-`PATH` run.
- Strong assertions on output bytes, not "build succeeded".

## Acceptance Tests

- **Root-module test**: `//esp_idf/private:sdkconfig_target_check_test` (Review Focus 1)
- **Root-module test**: `//esp_idf/private:flash_args_test`
- **Example**: `examples/hello_esp32` `//:hello_esp32_src_elf_machine_test` (94)
- **Example**: `examples/hello_esp32` `//:hello_esp32_src_image_test` (esp32)
- **Example**: `examples/hello_esp32` `//:hello_esp32_src_partition_table_test` (3 entries)
- **Example**: `examples/hello_esp32` `//:hello_esp32_src_flash_args_test` (0x1000, 0x8000, 0x10000)
- **Example**: `examples/hello_esp32` `//:hello_esp32_src_no_host_paths_test`
- **CI script**: `tests/source_build_stripped_path.sh` (Review Focus 3)
- **CI script**: `tests/source_build_rebuild_scope.sh` (Review Focus 4)

## Technical Debt & Production Readiness

- One opaque action (about 60 s cold); no per-file incremental build — the design's accepted cost.
- If n2 found that `tools.explicit()` does not reach a consumer, the source-build rule fails with a
  message that names the missing `tools` tags when it sees the host-`PATH` cmake toolchain.

## Decisions & Trade-offs

- **Red step (pass 2), decided without review:** the sdkconfig target check is
  `sdkconfig_target_check.sh` (POSIX sh), not Python: it runs before the CMake action and needs no
  interpreter, so its test does not wait on n2's Python. The stubs keep the root `bazel build //...`
  green: `esp_idf_firmware_info` writes empty placeholder files with the real output groups
  (`elf`, `app_bin`, `bootloader_bin`, `partition_table_bin`, `flash_args_json`), so successors can
  wire against `EspIdfFirmwareInfo` now; `esp_idf_toolchain_bundle`, `esp_idf_project_tree` and
  `esp_idf_source_build` carry `TODO(pr-3)`. The `esp_idf` extension creates a placeholder
  `esp_idf_src` (no download yet). `tests/checks/no_build_paths.sh` is new (the "no host paths"
  check); `//esp_idf/private:gen_esp32part` is a stub until it points into `@esp_idf_src`. The
  Review Focus 3 script also fails on an empty `.bin`, so the stubs cannot pass it.
- **Complexity 5 — boundary warning, kept.** The 5 stages are one contract: none of them is
  observable alone, and a split would leave a node whose tests cannot pass without the next one.
- **Review Focus 1 is an action, not an analysis error** — sdkconfig contents are not visible at
  analysis.
- **Review Focus 3 and 4 are CI scripts** — a Bazel test cannot strip its own host `PATH` or
  observe its own action cache.
- **Git is hidden with a shim**, not by trimming `/usr/bin` (other tools there are needed by
  `rules_foreign_cc`'s scripts).

## Inherited Dependencies — do not implement here

| Symbol / module | Owned by | State during this PR's green | What this PR does |
|---|---|---|---|
| chip gcc + zig host toolchains, `bazel_cc_hermetic` pin | n2 | real after n2's Green (H1-pinned) | resolves them through the bundle |
| `CHIPS` | n2 | real after n2's Green | reads `tool_prefix`, `bootloader_offset` |
| `//esp_idf/platforms:<chip>` | n2 | real after n2's Green | the bundle's transition target |
| `//esp_idf/private:idf_python` | n2 | real after n2's Green | `PYTHON` for CMake; runs the check, converter and `gen_esp32part` |
| `rules_foreign_cc` tools tags | n2 | real after n2's Green | uses `cmake()` |
| root module, `tests/run_examples.sh`, `ci.yml` | n1 | real | adds CI steps |

**Greenable independently?** no — needs n2 green (toolchains, `idf_python`, tools).

## Stack Context

**Stack**: bazel_esp_idf · slug **`#esp-idf`** — this PR is **3 of 10** · [#4](https://github.com/mantasindrasius/bazel-esp-idf/pull/4)
**Branch**: `pr-3-esp-idf` · **Base**: `pr-2-esp-idf`
**Successor**: `pr-4-esp-idf`. This PR's own GitHub URL is recorded here after submit.
**Kind**: feature · behaviour-adds — the `Type` from the header
**Workflow**: preset `feature` · planned by `/plan-red` · pass-2 = stubs for the owned surface + failing tests — the rows themselves are this changeset's `## Workflow`

Why the boundary falls here: the first firmware a user can build, and the provider every later
node (QEMU, flash, prebuilt, components) consumes.

### Owned API surface

- `esp_idf/defs.bzl` `esp_idf_firmware` (source path; the no-`sdkconfig` error until n6)
- `EspIdfFirmwareInfo`, `EspIdfToolchainBundleInfo`
- `esp_idf_toolchain_bundle`, `esp_idf_project_tree`, `esp_idf_source_build`, `esp_idf_firmware_info`
- `esp_idf/private/sdkconfig_target_check.sh`, `esp_idf/private/flash_args.py`
- extension `esp_idf`, `@esp_idf_src//:all`
- `tests/checks/esp_image.sh`
- `examples/hello_esp32` (`:hello_esp32_src`)
- `tests/source_build_stripped_path.sh`, `tests/source_build_rebuild_scope.sh`

### Green wave

**Wave:** 3 of 8
**Node:** n3
**Concurrent with:** none — this node is alone in its wave
**Blocks:** n4 (a real `EspIdfFirmwareInfo` to boot), n5 (`EspIdfFirmwareInfo`, the toolchain bundle, the macro), n6 (the macro, the extension, `EspIdfFirmwareInfo`)

Real dependency edges, as opposed to the branch line:

    n1 → n2    n2 → n3, n6    n3 → n4, n5, n6    n4 → n6, n7    n6 → n7, n8    n8 → n9    n1…n9 → n10

### Greenable independently?

**no — blocked by n2** (`pr-2-esp-idf`): every example test drives n2's toolchains and
`idf_python`; the root tests run through `idf_python`. A test still red for that reason is
blocked-on-n2, not a failure.

### Trunk-merge safety

**When this PR merges alone:** `bazel build //...` and `bazel test //...` in the root pass;
`examples/hello_esp32` is new and green; `esp_idf_legacy` and `toolchains` are unchanged. A
firmware without `sdkconfig` fails at analysis with a message that says the prebuilt path is not
available yet — no green example uses it.

## References

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md)
