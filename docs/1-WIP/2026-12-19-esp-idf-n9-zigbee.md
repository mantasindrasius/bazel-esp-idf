# Changeset: esp32c6 and esp32h2 Zigbee firmware — end device on the prebuilt path, coordinator on the source path

**Date**: 2026-12-19
**Status**: ✅ Complete
**Type**: Feature
**Behaviour**: adds
**Complexity**: 4 — two new chips in use (esp32c6, esp32h2) and two new example workspaces, one of them with registry-pinned managed components; no new rule API

## Workflow

- [wf 1] ✅ 2026-12-19 `/plan-red` Plan — PRD, changeset, initial discovery · PRD + this file @ `db2b7e6`
  - [x] Record initial discovery
  - [x] Cross-check docs/todo/ and docs/code-issues/
  - [x] Create/update PRD documentation
  - [x] Create changeset
- [wf 2] ✅ 2026-12-19 `/plan-red` Red — acceptance and failing tests, committed · 8 failing: 4 in examples/zigbee_ed_esp32c6, 4 in examples/zigbee_zc_esp32h2 (stop at analysis on n8's empty hub) — commit 2
  - [x] Build and baseline healthy (Step 7)
  - [x] Create failing acceptance tests
  - [x] Run acceptance tests (verify they fail)
  - [x] TDD Red — write failing unit/integration tests
  - [x] Tests committed with the changeset
- [wf 3] ✅ 2026-12-19 `/green #glm` Green — implement until every red test passes · 8/8 green @ `HEAD` of the green commit (both examples 4/4; the red fixtures' pin corrected to the H1 bazel_cc_hermetic commit first) ·
  - [x] `examples/zigbee_ed_esp32c6/`: a Zigbee end device (the IDF/esp-zigbee light-bulb example, ported) on the **prebuilt** path, `chip = "esp32c6"`, no `sdkconfig` — the Zigbee stack comes from `esp32c6-libs-4.0.0` (`CONFIG_ZB_ENABLED=y`, `CONFIG_ZB_ZED=y`, the `esp-zigbee` libs) — ported to the package's modern `esp_zigbee.h` API (deferred answer above)
  - [x] `examples/zigbee_zc_esp32h2/`: a Zigbee coordinator on the **source** path, `chip = "esp32h2"`, `sdkconfig.defaults` with `CONFIG_ZB_ENABLED=y` and `CONFIG_ZB_ZCZR=y`; managed `espressif/esp-zigbee-lib` and `espressif/esp-zboss-lib` pinned in `dependencies.lock` (written with `bazel run @bazel_esp_idf//esp_idf:update_components`) — `CONFIG_ZB_SDK_1xx=y` added: the classic `esp_zb_*` API is the component's compat layer, switched on by this Kconfig option
  - [x] Each example's `MODULE.bazel`: `bazel_dep(bazel_esp_idf)` + `local_path_override("../..")`, its own `git_override(bazel_cc_hermetic)`, `bazel_skylib` for the analysis test; the h2 example adds `esp_idf.components(...)` + `use_repo(esp_idf, "idf_components")` — both pins are the H1 merge commit `b7d08c0` (the red commit's `c924475` predates H1 and failed module resolution); both register the root python/cc hub toolchains and the rules_foreign_cc tools tags, as every other example does
  - [x] Fix chip-specific gaps for esp32c6 / esp32h2 in the predecessor rules (n3 source path, n6 prebuilt path) where the tests find them — `CHIPS` data first, rule code only where data cannot do it — no chip data was wrong; the tests found four bug-level gaps in predecessor code instead, each recorded in `docs/deferred-answers/` (libs link group, hub naming, qemu zig target, plus the API layer)
  - [x] Acceptance: `examples/zigbee_ed_esp32c6` `//:zigbee_ed_esp32c6_elf_machine_test` passes — 4/4 green
  - [x] Acceptance: `examples/zigbee_ed_esp32c6` `//:zigbee_ed_esp32c6_image_test` passes — 4/4 green
  - [x] Acceptance: `examples/zigbee_ed_esp32c6` `//:zigbee_ed_esp32c6_symbols_test` passes — asserts `esp_zigbee_init` (deferred answer `docs/deferred-answers/2026-12-19-esp-idf-n9-prebuilt-zigbee-api.md`)
  - [x] Acceptance: `examples/zigbee_ed_esp32c6` `//:zigbee_ed_esp32c6_qemu_unsupported_test` passes
  - [x] Acceptance: `examples/zigbee_zc_esp32h2` `//:zigbee_zc_esp32h2_elf_machine_test` passes — 4/4 green
  - [x] Acceptance: `examples/zigbee_zc_esp32h2` `//:zigbee_zc_esp32h2_image_test` passes
  - [x] Acceptance: `examples/zigbee_zc_esp32h2` `//:zigbee_zc_esp32h2_symbols_test` passes — asserts `esp_zb_init` (the compat API, enabled by `CONFIG_ZB_SDK_1xx=y`)
  - [x] Acceptance: `examples/zigbee_zc_esp32h2` `//:zigbee_zc_esp32h2_qemu_unsupported_test` passes
- [wf 4] ⏳ `/pr-wrap #glm` Wrap — validate, clean up, verification, docs, then open the PR ready ·
  - [x] Verification executed — result recorded
  - [x] `docs/features/zigbee.md` — create it from the PRD: which chip and path each role uses, the Zigbee sdkconfig, the pinned libraries
  - [x] `docs/features/firmware.md` — chip table: esp32c6 and esp32h2 build only (no QEMU machine)
  - [x] `README.md` — supported chips line; the two Zigbee examples
  - [x] `docs/changelog/2026-12-19-esp-idf-zigbee.md` — the PRD's changelog entry
  - [x] `docs/changesets/2026-12-19-esp-idf-n9-zigbee.md` — write the history entry
  - [x] (optional) `/validate-changes` risk pass — run if Green changed predecessor rule code (chip gaps)

## Initial Discovery

Full codebase exploration that grounded this plan:
[initial-discovery.md](./2026-12-19-esp-idf-n9-zigbee-initial-discovery.md).

State A below is distilled from that file. Do not duplicate grep traces or file dumps here.

## Deferred Answers

- `docs/deferred-answers/2026-12-19-esp-idf-n9-prebuilt-zigbee-api.md` — the ZED uses the package's
  modern `esp_zigbee.h` API; the symbols test asserts `esp_zigbee_init` (the planned classic
  `esp_zb_*` API is unreachable in the arduino-esp32 4.0.0 package).
- `docs/deferred-answers/2026-12-19-esp-idf-n9-libs-link-group.md` — the n6 libs generator's link
  group now covers every shipped archive (a file beyond this changeset's declared rule list; the
  ZED firmware cannot link without it).

- `docs/deferred-answers/2026-12-19-esp-idf-n9-components-hub-naming.md` — the components hub's
  subpackages expose a `filegroup` instead of an `alias` (aliases are transparent in analysis;
  two managed components collided on the name `src`).
- `docs/deferred-answers/2026-12-19-esp-idf-n9-qemu-zig-target.md` — the QEMU deps build now
  prefers the toolchain's declared target triple (the hub never set `target_gnu_system_name`, so
  every fresh build produced a triple zig 0.17.1 rejects).

## Prerequisites

### Deferred TODOs

*(Scanned `docs/todo/`: empty.)*

### Code Issues

*(Scanned `docs/code-issues/`: empty.)*

## Affected Files and Docs

- **Examples**: `examples/zigbee_ed_esp32c6/` (new workspace), `examples/zigbee_zc_esp32h2/`
  (new workspace, with `dependencies.lock` and `main/idf_component.yml`)
- **Rules** (only if the tests find a chip gap): `esp_idf/chips.bzl`,
  `esp_idf/private/prebuilt_build.bzl`, `esp_idf/private/source_build.bzl`
- **Docs** (at wrap): `docs/features/zigbee.md` (new), `docs/features/firmware.md`, `README.md`,
  `docs/changelog/…`, `docs/changesets/…`

## Related Feature Documentation

- PRD: [PRD-2026-12-19-esp-idf-n9-zigbee.md](./PRD-2026-12-19-esp-idf-n9-zigbee.md)
- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md) G3, G10
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md) node E9

## Summary

Build two Zigbee firmwares: an end device on esp32c6 through the prebuilt path, and a coordinator
on esp32h2 through the source path with the Zigbee libraries as pinned managed components. Both
are build-only: their ELF, image and Zigbee symbols are checked, and a QEMU test on them fails at
analysis because QEMU has no machine for these chips.

## Background

The ESP Zigbee SDK is one of the reference's SDKs (design G10) and the first one this module
supports. It needs the 802.15.4 radio of esp32c6 and esp32h2. QEMU has no machine for either chip
(G3), so the proof stops at the build. The two roles use the two paths on purpose: the
`esp32c6-libs-4.0.0` package already ships `CONFIG_ZB_ENABLED=y`, `CONFIG_ZB_ZED=y` and the
`esp-zigbee` libraries (spike-verified 2026-12-19), which fits an end device on the prebuilt path;
a coordinator needs `CONFIG_ZB_ZCZR=y`, which needs a project `sdkconfig` and so the source path,
with the Zigbee libraries from the component registry.

## Scope

- **Examples**: `zigbee_ed_esp32c6` (prebuilt, ZED), `zigbee_zc_esp32h2` (source, ZC, managed
  components)
- **Rules**: chip-specific fixes only where the tests need them
- **Testing**: 4 tests per example (ELF machine, image, symbols, QEMU refusal)
- **Docs**: `docs/features/zigbee.md` (new) at wrap

## Technical Changes

### State A (Current — what the predecessors deliver by this node's Green)

- n2: `CHIPS["esp32c6"]` and `CHIPS["esp32h2"]` (riscv32, `riscv32-esp-elf-`, `qemu_machine = None`,
  `bootloader_offset = 0x0`), their platforms and gcc toolchains.
- n3: source path; n6: prebuilt path with `@esp_idf_libs_esp32c6` and `@esp_idf_libs_esp32h2`;
  n4: `esp_idf_qemu_test`, which fails at analysis for a chip with `qemu_machine = None`.
- n8: `esp_idf.components(manifest, lock)`, `@idf_components`, `managed_components` on the source
  path, `update_components`.
- n7: riscv (esp32c3) proven on both paths — the nearest chip family.
- No Zigbee firmware and no esp32c6/esp32h2 example.

### State B (Target)

- `examples/zigbee_ed_esp32c6`: `esp_idf_firmware(name = "zigbee_ed_esp32c6", chip = "esp32c6", srcs = [...])`
  — no `sdkconfig`, prebuilt path. It links the `esp-zigbee` libs from the libs package.
- `examples/zigbee_zc_esp32h2`: `esp_idf_firmware(name = "zigbee_zc_esp32h2", chip = "esp32h2", srcs = [...], sdkconfig = "sdkconfig.defaults", managed_components = ["@idf_components//espressif__esp-zigbee-lib", "@idf_components//espressif__esp-zboss-lib"])`.
- Both: ELF e_machine 243, a valid ESP image for the chip, `esp_zb_init` defined, and an
  `esp_idf_qemu_test` on the firmware fails at analysis with a message that names the chip.

### Delta (What's Changing)

#### `examples/zigbee_ed_esp32c6/` (new)
- **Integration**: `MODULE.bazel`, `BUILD.bazel`, `main/` (ZED app), `.bazelrc`, `.bazelversion`,
  `run_examples.modes` (`test //...`, `test -c opt //...`).

#### `examples/zigbee_zc_esp32h2/` (new)
- **Integration**: as above, plus `sdkconfig.defaults`, `main/idf_component.yml`,
  `dependencies.lock`.

#### `esp_idf/chips.bzl`, `esp_idf/private/*.bzl` (conditional)
- **Implementation**: only the chip-specific gaps the tests expose.

## Verification

**Method:** V1, fail→pass — build-only acceptance tests in the two example workspaces.
**Command:** `tests/run_examples.sh zigbee_ed_esp32c6 zigbee_zc_esp32h2`
**Before:** recorded 2026-12-19, commit 2. n9 adds two example workspaces and no rule code; its
tests fail through the predecessors' stubs (n3, n4, n6, n8). The root module is unchanged.
- `cd examples/zigbee_ed_esp32c6 && bazel test //... --keep_going --test_output=errors` → `Executed 4 out of 4 tests: 4 fail locally.`
  - `zigbee_ed_esp32c6_elf_machine_test`, `_symbols_test` — `not an ELF file: ./zigbee_ed_esp32c6.elf` (n6 stub)
  - `zigbee_ed_esp32c6_image_test` — `offset 0 is past the end of ./zigbee_ed_esp32c6.bin (0 bytes)` (n6 stub)
  - `zigbee_ed_esp32c6_qemu_unsupported_test` — `Expected failure of target_under_test, but found success` (n4 stub)
- `cd examples/zigbee_zc_esp32h2 && bazel test //... --keep_going` → no test is built:
  `no such package '@@bazel_esp_idf++esp_idf+idf_components//espressif__esp-zigbee-lib'` (and
  `…//espressif__esp-zboss-lib`) — the n8 hub is an empty placeholder, so the 4 coordinator tests
  stop at analysis.
**After:** all 8 tests pass in `test //...` and `test -c opt //...`.

**After:** all green, recorded 2026-12-19 at the wrap (`/pr-wrap` step 2, `bazel --nohome_rc`):
`bazel build //...` (38 targets), `bazel test //esp_idf/...` (13/13),
`tests/run_examples.sh zigbee_ed_esp32c6` (4/4), `tests/run_examples.sh zigbee_zc_esp32h2`
(4/4), and — because Green edited shared rule code (`esp_idf/private/libs_build.bzl`,
`esp_idf/extensions.bzl`, `esp_idf/private/project.bzl`, `esp_idf/qemu/build.bzl`) —
`tests/run_examples.sh hello_esp32c3` (7/7), the riscv regression check the Testing Plan names.
`buildifier` on the changed `.bzl`/`BUILD` files: clean. The `/validate-changes` risk pass ran
against `origin/pr-8-esp-idf...HEAD`: the four predecessor-code fixes are the four deferred
answers below, no deletions, inherited symbols intact.

V1 boot (QEMU) is not reachable: Espressif QEMU has no esp32c6 or esp32h2 machine. The analysis
refusal test proves that a boot test cannot be silently skipped on these chips.

## Testing Plan

### Testing Strategy

**The PR's tests**: `tests/run_examples.sh zigbee_ed_esp32c6` and
`tests/run_examples.sh zigbee_zc_esp32h2`. If Green edits shared rule code for a chip gap, also
`tests/run_examples.sh hello_esp32c3` — the riscv path that must not move.

**Primary test approach:** example workspaces: only a real link proves the Zigbee libraries are
in the image.

### Testing Options Analysis

#### Option 1: Example workspaces (chosen)
**Test level**: Example workspace
**Scope**: the prebuilt ZED and the source-path ZC, each with ELF, image, symbol and QEMU-refusal
checks.
**Assertions**:
- e_machine 243 (riscv) for both
- `tests/checks/esp_image.sh <app_bin> esp32c6` / `esp32h2`
- `esp_zb_init` defined in `.symtab`
- `analysistest` with `expect_failure = True` on `esp_idf_qemu_test(firmware = …)`, message names the chip

#### Option 2: Root-module analysis test only
**Trade-offs**: n4 already has the refusal test on a fake firmware; repeating it on fake data
proves nothing new. The value here is the real firmware. Rejected.

### Testing Principles Applied

- Hermetic: no host Zigbee tools; the libraries come from the pinned libs package and the pinned lock.
- Strong assertions: a Zigbee symbol, not only "the ELF exists".

## Acceptance Tests

- **Example**: `examples/zigbee_ed_esp32c6` `//:zigbee_ed_esp32c6_elf_machine_test` — e_machine 243
- **Example**: `examples/zigbee_ed_esp32c6` `//:zigbee_ed_esp32c6_image_test` — `esp_image.sh … esp32c6`
- **Example**: `examples/zigbee_ed_esp32c6` `//:zigbee_ed_esp32c6_symbols_test` — `esp_zb_init`, `app_main`
- **Example**: `examples/zigbee_ed_esp32c6` `//:zigbee_ed_esp32c6_qemu_unsupported_test` — analysis failure names `esp32c6`
- **Example**: `examples/zigbee_zc_esp32h2` `//:zigbee_zc_esp32h2_elf_machine_test` — e_machine 243
- **Example**: `examples/zigbee_zc_esp32h2` `//:zigbee_zc_esp32h2_image_test` — `esp_image.sh … esp32h2`
- **Example**: `examples/zigbee_zc_esp32h2` `//:zigbee_zc_esp32h2_symbols_test` — `esp_zb_init`, `app_main`
- **Example**: `examples/zigbee_zc_esp32h2` `//:zigbee_zc_esp32h2_qemu_unsupported_test` — analysis failure names `esp32h2`

## Technical Debt & Production Readiness

- No runtime proof: neither chip boots in CI. A real-device check is not planned (no V4 node).
- The ZED app is a port; it is not kept in sync with upstream esp-zigbee examples.

## Decisions & Trade-offs

- **Red step (pass 2), decided without review:** the coordinator pins `espressif/esp-zigbee-lib`
  2.1.1 and `espressif/esp-zboss-lib` 1.6.9 (the newest non-yanked versions in the component
  registry on 2026-12-19, with their registry `component_hash`); the lock has no `manifest_hash`
  until Green regenerates it with `bazel run //esp_idf:update_components`. Both sources are minimal
  (`esp_zb_init`, `esp_zb_start`, `esp_zb_stack_main_loop`, a signal handler that logs); Green may
  grow the end device into the light-bulb port. Each workspace has its own skylib analysis test
  (`tests/analysis_test.bzl`, `bazel_skylib` already in the graph) and `tests/elf_symbols.sh`. The
  coordinator uses a custom `partitions.csv` with the `zb_storage` and `zb_fct` partitions the
  Zigbee stack needs.
- **ED on the prebuilt path, ZC on the source path.** The libs package fixes the Zigbee role to
  ZED (`CONFIG_ZB_ZED=y`); a coordinator needs its own `sdkconfig`. Each path gets one real SDK
  user.
- **Build-only is the honest limit**, not a shortcut: there is no QEMU machine. The refusal test
  makes the limit explicit.
- **No new rule surface.** If a chip needs different data (offsets, tool prefix), it goes into
  `CHIPS`; rule code changes only when data cannot do it.

## Inherited Dependencies — do not implement here

| Symbol / module | Owned by | State during this PR's green | What this PR does |
|---|---|---|---|
| `CHIPS["esp32c6"]`, `CHIPS["esp32h2"]`, their platforms and toolchains | n2 | green | uses them; fixes only a wrong data value |
| `esp_idf_firmware` source path | n3 | green | builds the ZC through it |
| `esp_idf_qemu_test` and its `qemu_machine = None` refusal | n4 | green | asserts the refusal on real firmwares |
| prebuilt path, `@esp_idf_libs_esp32c6` | n6 | green | builds the ZED through it |
| `managed_components`, `esp_idf.components`, `update_components` | n8 | green before this PR's green (wave 7) | pins `esp-zigbee-lib`, `esp-zboss-lib` |

**Greenable independently?** no — needs n8 green first (the coordinator's managed components).

## Stack Context

**Stack**: bazel_esp_idf · slug **`#esp-idf`** — this PR is **9 of 10** · [#10](https://github.com/mantasindrasius/bazel-esp-idf/pull/10)
**Branch**: `pr-9-esp-idf` · **Base**: `pr-8-esp-idf`
**Successor**: `pr-10-esp-idf`. This PR's own GitHub URL is recorded here after submit.
**Rebase record**: the branch was rebased onto `pr-8-esp-idf` (`2514624`) after n8's wrap
(supervisor pre-run decision); `origin/pr-8-esp-idf..HEAD` holds only this PR's two `9/10`
commits.
**Kind**: feature · behaviour-adds — the `Type` from the header
**Workflow**: preset `feature` · planned by `/plan-red` · pass-2 = failing tests only (no owned stub surface) — the rows themselves are this changeset's `## Workflow`

Why the boundary falls here: the first SDK on top of the finished rules — two example workspaces
that use every predecessor (both paths, managed components, the QEMU refusal) and add no rule API.

### Owned API surface

- `examples/zigbee_ed_esp32c6/`
- `examples/zigbee_zc_esp32h2/`
- No rule symbols. Chip-gap fixes in predecessor files are bug-level changes to green code, not new surface.

### Green wave

**Wave:** 7 of 8
**Node:** n9
**Concurrent with:** none — this node is alone in its wave
**Blocks:** n10 (the 3-host matrix runs these examples too)

Real dependency edges, as opposed to the branch line:

    n1 → n2    n2 → n3, n6    n3 → n4, n5, n6    n4 → n6, n7    n6 → n7, n8    n8 → n9    n1…n9 → n10

### Greenable independently?

**no — blocked by n8** (`pr-8-esp-idf`): `zigbee_zc_esp32h2_*` tests drive n8's managed
components; the ZED tests drive n6's prebuilt path and the refusal tests drive n4. A test still red
for that reason is blocked-on-n8, not a failure.

### Trunk-merge safety

**When this PR merges alone:** the root build stays green (`bazel build //...`); the two new
examples are green (`tests/run_examples.sh zigbee_ed_esp32c6 zigbee_zc_esp32h2`) and no existing
example changes. A chip-gap fix in shared rule code is proven by `tests/run_examples.sh hello_esp32c3`.

## References

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md)
- PRD: [PRD-2026-12-19-esp-idf-n9-zigbee.md](./PRD-2026-12-19-esp-idf-n9-zigbee.md)
