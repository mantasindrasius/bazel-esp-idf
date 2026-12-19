# Changeset: `esp_idf_component`, pinned managed components, custom partition tables

**Date**: 2026-12-19
**Status**: 🚧 In Progress
**Type**: Feature
**Behaviour**: adds
**Complexity**: 5 — a new public rule (`esp_idf_component`) and new `esp_idf_firmware` attributes (public API), a new module-extension tag that downloads registry archives (`esp_idf.components`), and a change that reaches both build paths and a new example workspace

## Workflow

- [wf 1] ✅ 2026-12-19 `/plan-red` Plan — PRD, changeset, initial discovery · PRD + this file @ `117ede6`
  - [x] Record initial discovery
  - [x] Cross-check docs/todo/ and docs/code-issues/
  - [x] Create/update PRD documentation
  - [x] Create changeset
- [wf 2] ✅ 2026-12-19 `/plan-red` Red — acceptance and failing tests, committed · 7 failing: 2 root tests (lock parser, Review Focus 5) and 5 in examples/components (4 stop at analysis on the empty hub) — commit 2
  - [x] Build and baseline healthy (Step 7)
  - [x] Create failing acceptance tests
  - [x] Run acceptance tests (verify they fail)
  - [x] TDD Red — write failing unit/integration tests
  - [x] Tests committed with the changeset
- [wf 3] ✅ 2026-12-19 `/green` Green — implement until every red test passes · 7/7 green @ `2ec8b4a` (the green work landed in `8826a79` → `7c25a09` → `2ec8b4a`, format fixes after) · the two root tests (lock parser, Review Focus 5) and the 5 examples/components tests all pass
  - [x] `esp_idf/private/component.bzl`: `esp_idf_component(name, srcs, hdrs, includes, requires, priv_requires, deps)` returns `EspIdfComponentInfo` and, on the prebuilt path, a `CcInfo` (a `cc_library` on the chip toolchain); exported from `esp_idf/defs.bzl`
  - [x] Source path: `esp_idf_project_tree` puts each component under `components/<name>/` with a generated `CMakeLists.txt` that calls `idf_component_register(SRCS … INCLUDE_DIRS … REQUIRES … PRIV_REQUIRES …)`; `deps` become `REQUIRES` of the component names
  - [x] `esp_idf/private/components_lock.bzl`: `parse_dependencies_lock(content)` returns one entry per locked registry component (name, version, registry URL, hash); it never resolves a version
  - [x] `esp_idf/extensions.bzl`: tag `esp_idf.components(manifest, lock)`; one repo per locked component, downloaded from the lock's registry URL and checked against the lock's hash; hub `@idf_components` with `//espressif__<name>` targets
  - [x] `esp_idf_firmware` attributes `components`, `managed_components`, `partitions`; managed components go into the CMake project as local components (`IDF_COMPONENT_MANAGER=0` stays)
  - [x] Managed components on a firmware without `sdkconfig` fail in the **analysis** phase of the prebuilt firmware rule with a message that contains `add an sdkconfig`
  - [x] `partitions` on both paths: prebuilt runs `gen_esp32part` on the CSV; source path adds `CONFIG_PARTITION_TABLE_CUSTOM=y` and `CONFIG_PARTITION_TABLE_CUSTOM_FILENAME` to the effective sdkconfig and puts the CSV into the project
  - [x] `esp_idf/private/update_components.sh` + `//esp_idf:update_components` (`bazel run`): runs the hermetic `idf_component_manager` from `idf_pip` to refresh a `dependencies.lock` in the caller's workspace
  - [x] `examples/components/`: local component `blink_led` (`requires = ["driver"]`), firmware on both paths, managed `espressif/led_strip` on the source path, `partitions.csv` with a 2 MB factory app, `MODULE.bazel` with its own `git_override(bazel_cc_hermetic)` and `esp_idf.components(...)`
  - [x] Acceptance: `//esp_idf/tests:managed_components_need_sdkconfig_test` passes
  - [x] Acceptance: `//esp_idf/tests:components_lock_test` passes
  - [x] Acceptance: `examples/components` `//:components_src_symbols_test` passes
  - [x] Acceptance: `examples/components` `//:components_pre_symbols_test` passes
  - [x] Acceptance: `examples/components` `//:managed_led_strip_symbols_test` passes
  - [x] Acceptance: `examples/components` `//:partition_table_test` passes
  - [x] Acceptance: `examples/components` `//:boot_test` passes
- [wf 4] ⬜ `/pr-wrap #glm` Wrap — validate, clean up, verification, docs, then open the PR ready ·
  - [x] Verification executed — result recorded
  - [ ] `docs/features/components.md` — create it from the PRD: `esp_idf_component`, managed components (source path only), the lock refresh command
  - [ ] `docs/features/firmware.md` — the `components`, `managed_components` and `partitions` attributes
  - [ ] `docs/architecture.md` — apply the `### Architecture Update`
  - [ ] `README.md` — API table: `esp_idf_component`, the `esp_idf.components` tag
  - [ ] `docs/changelog/2026-12-19-esp-idf-components-partitions.md` — the PRD's changelog entry
  - [ ] `docs/changesets/2026-12-19-esp-idf-n8-components-partitions.md` — write the history entry
  - [ ] (optional) `/validate-changes` risk pass — run if Green touched files outside `## Affected Files and Docs`

**Last Synced with Code**: 2026-12-19 (via /validate-changes at wrap, on the rebased head)

### Change Validation (/validate-changes)

**Status**: ✅ Implementation matches plan · **Risk level**: Low — run 2026-12-19 at wrap.

- Stack gate: `/pr-stack-rebase` (single mode) rebased this PR's 6 own commits
  (`04cdc54…d6cd442`) onto `origin/pr-7-esp-idf` (94b9320); leak check passed —
  `origin/pr-7-esp-idf..HEAD` holds only `(#esp-idf 8/10)` commits; force-pushed with lease.
  Conflicts in `esp_idf/defs.bzl` and `esp_idf/tests/BUILD.bazel` resolved by union (pr-7's
  flash/monitor surface + this PR's component additions).
- Deletion safety: no deleted files in `origin/pr-7-esp-idf...HEAD`; every `## Inherited
  Dependencies` symbol still present; no predecessor-owned file touched.
- Build/tests on the rebased head: `bazel --nohome_rc build //...` ✅; `bazel --nohome_rc test
  //...` ✅ 14/14; `tests/run_examples.sh components` ✅ 5/5; `tests/run_examples.sh hello_esp32`
  ✅ 11/11. `buildifier` on all changed `.bzl`/`BUILD` files ✅ clean.
- Fixes applied at wrap (Minor cleanup): the stale `TODO(pr-8)` planning-stub comment removed from
  `esp_idf/private/source_build.bzl` — the work it named (components into the project tree) is
  implemented and proven by the example's tests.
- Security: every downloaded archive pinned by `sha256`; the lock's `component_hash` cross-checked
  against the registry's API record before download; `update_components.sh` POSIX (`set -eu`, no
  GNU-only flags), errors named at every trust boundary.

### From /validate-changes (Code Quality)

- ℹ️ `_idf_component_repo_impl` fetches the registry's `version.json` without an archive pin —
  it is metadata cross-checked against the lock's `component_hash`; the downloaded archive itself
  is pinned by the tag's `sha256s`. Recorded in the Green decisions; accepted as designed.

## Initial Discovery

Full codebase exploration that grounded this plan:
[initial-discovery.md](./2026-12-19-esp-idf-n8-components-partitions-initial-discovery.md).

State A below is distilled from that file. Do not duplicate grep traces or file dumps here.

## Prerequisites

*(Both tables below were empty at planning time — nothing to reconcile. Outcome: no deferred-work
records existed to resolve, and the green work created none: no `docs/todo/` or
`docs/code-issues/` entries were needed, and no planned scope was deferred.)*

### Deferred TODOs

*(Scanned `docs/todo/`: empty.)*

### Code Issues

*(Scanned `docs/code-issues/`: empty — nobody has analysed this repo's code yet. This node grows
`esp_idf/private/project.bzl` and `esp_idf/extensions.bzl`, which n3 and n6 write.)*

## Affected Files and Docs

- **Rules**: `esp_idf/defs.bzl` (export `esp_idf_component`; macro attributes `components`,
  `managed_components`, `partitions`), `esp_idf/private/component.bzl` (new),
  `esp_idf/private/components_lock.bzl` (new), `esp_idf/private/project.bzl` (components tree,
  custom partition table), `esp_idf/private/prebuilt_build.bzl` (components as `cc_library`,
  `partitions`, the analysis check), `esp_idf/private/source_build.bzl` (partition CSV input)
- **Extension**: `esp_idf/extensions.bzl` (tag `components`, hub `idf_components`)
- **Tools**: `esp_idf/private/update_components.sh` (new), `esp_idf/BUILD.bazel` (`:update_components`)
- **Tests**: `esp_idf/tests/BUILD.bazel` (RF5 analysis test, `components_lock_test`),
  `esp_idf/tests/components_lock_test.bzl` (inline fixture lock), `esp_idf/tests/firmware_analysis_test.bzl`
- **Examples**: `examples/components/` (new workspace)
- **Docs** (at wrap): `docs/features/components.md` (new), `docs/features/firmware.md`,
  `docs/architecture.md`, `README.md`, `docs/changelog/…`, `docs/changesets/…`

## Related Feature Documentation

- PRD: [PRD-2026-12-19-esp-idf-n8-components-partitions.md](./PRD-2026-12-19-esp-idf-n8-components-partitions.md)
- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md) §5, §6 (G1, G8, G9)
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md) node E7, Review Focus 5

## Summary

Add `esp_idf_component` for user components on both build paths, a module-extension tag that pins
IDF Component Manager dependencies from a `dependencies.lock`, and a `partitions` attribute for a
custom partition table on both paths. Managed components work on the source path only, and a
firmware without `sdkconfig` that names them fails at analysis with a clear message.

## Background

ESP-IDF projects are made of components. The reference (`@wix/maker-esp-idf`) has
`espIdfComponent({componentName, srcs, includeDirs, requires})` and lets the IDF Component Manager
download registry components at build time. In this module a build action never downloads
(`AGENTS.md` NEVER list; `IDF_COMPONENT_MANAGER=0`), so the registry components must be fetched
by a module extension, pinned by the hashes in the lock file the Component Manager writes
(design §6, G8). A custom `partitions.csv` is common in real firmware (G9). The prebuilt path has
no CMake-to-Bazel translator, so managed components there are refused, not half-supported.

## Scope

- **Rules**: `esp_idf_component`; `esp_idf_firmware(components, managed_components, partitions)`
- **Extension**: `esp_idf.components(manifest, lock)` → `@idf_components`
- **Tools**: `bazel run //esp_idf:update_components`
- **Examples**: `examples/components` (local + managed components, custom partitions, boot test)
- **Testing**: Review Focus 5 analysis test, lock-parser unit test, the example's 5 tests
- **Docs**: `docs/features/components.md` (new), `docs/features/firmware.md` updated at wrap

## Technical Changes

### State A (Current — what the predecessors deliver by this node's Green)

- n2: `CHIPS`, the chip toolchains, `//esp_idf/private:idf_python` with all of `idf_pip`
  (`idf_component_manager` included).
- n3: `esp_idf_firmware` (source path), `esp_idf_project_tree` (top-level `CMakeLists.txt`,
  `main/` component, forced `CONFIG_APP_REPRODUCIBLE_BUILD=y` and `CONFIG_IDF_TARGET`),
  `esp_idf_source_build` with `IDF_COMPONENT_MANAGER=0`, `EspIdfFirmwareInfo`, extension `esp_idf`
  with `@esp_idf_src`.
- n4: `esp_idf_qemu_test` (boot test on esp32).
- n6: the prebuilt path: `esp_idf_prebuilt_build` (`cc_binary` on the chip platform, the default
  single-app partition table through `gen_esp32part`, `esptool elf2image`), the macro's
  no-`sdkconfig` branch, `@esp_idf_libs_<chip>`.
- No component rule, no `components` / `managed_components` / `partitions` attributes, no
  `components` tag.

### State B (Target)

- `esp_idf_component(name, srcs, hdrs, includes, requires, priv_requires, deps)` returns
  `EspIdfComponentInfo(name, srcs, hdrs, includes, requires, priv_requires, deps)`. On the prebuilt
  path the firmware links it as a `cc_library` with the chip's copts; on the source path the
  project tree has `components/<name>/` with the files and a generated `CMakeLists.txt`.
- `esp_idf.components(manifest, lock)`: the extension parses `dependencies.lock`; for each
  registry component it creates one repo from the lock's download URL, checked against the lock's
  hash, and a hub `@idf_components` with one target per component (`//espressif__led_strip`). It
  never resolves versions. The repo is fetched by Bazel, not by the build action.
- `managed_components` on the source path: each component's tree goes into the project as a local
  component. On a firmware without `sdkconfig`, the prebuilt firmware rule fails in analysis:
  `esp_idf_firmware(name = "<n>"): managed_components work on the source path only — add an sdkconfig`.
- `partitions = "partitions.csv"`: prebuilt path → `gen_esp32part` makes the table; source path →
  the CSV goes into the project and the effective sdkconfig gets
  `CONFIG_PARTITION_TABLE_CUSTOM=y` and `CONFIG_PARTITION_TABLE_CUSTOM_FILENAME="partitions.csv"`.
  Both give `partition_table_bin` and the same `flash_args` offset `0x8000`.
- `bazel run //esp_idf:update_components -- <manifest dir>` refreshes `dependencies.lock` with the
  hermetic Component Manager (the one action allowed to reach the registry, because it is a
  developer command, not a build action).

### Delta (What's Changing)

#### `esp_idf/private/component.bzl` (new)
- **API**: `esp_idf_component` rule, `EspIdfComponentInfo` provider.

#### `esp_idf/private/components_lock.bzl` (new)
- **API**: `parse_dependencies_lock(content)` — a pure function, so a unit test reaches it
  without a repository rule.

#### `esp_idf/extensions.bzl`
- **API**: tag class `components(manifest, lock)`; repos per component; hub `idf_components`.

#### `esp_idf/defs.bzl`
- **API**: export `esp_idf_component`; `esp_idf_firmware` passes `components`,
  `managed_components`, `partitions` to the path it selects (both paths get all three; the prebuilt
  rule rejects `managed_components`).

#### `esp_idf/private/project.bzl`, `source_build.bzl`, `prebuilt_build.bzl`
- **Implementation**: components tree and custom partition table (source); `cc_library` per
  component, `partitions` CSV and the RF5 analysis check (prebuilt).

#### `esp_idf/private/update_components.sh`, `esp_idf/BUILD.bazel`
- **Tool**: the `bazel run` lock-refresh target.

#### `examples/components/` (new)
- **Integration**: `blink_led` local component, `:components_src` and `:components_pre`
  firmwares (esp32), `espressif/led_strip` on `:components_src`, `partitions.csv` (2 MB factory).

### Architecture Update

- **Doc:** `docs/architecture.md` — sections "Source path" and "Prebuilt path", plus a new section
  "Components"
- **Update:** a user component is one provider (`EspIdfComponentInfo`) read by both paths; the
  source path renders it as an IDF component directory, the prebuilt path as a `cc_library`.
  Managed components come from the `esp_idf.components` extension (repos pinned by the lock's
  hashes) and reach only the source path; the prebuilt rule refuses them in analysis.

## Verification

**Method:** V1, fail→pass — Review Focus 5 analysis test, a lock-parser unit test, and the
`examples/components` workspace tests.
**Command:** `bazel test //esp_idf/...` in the root, then `tests/run_examples.sh components`.
**Before:** recorded 2026-12-19, commit 2. Baseline on this branch before the red step: root
`bazel build //...` passes; the tests n2–n7 own fail for their own reasons (inherited).

- `bazel test //esp_idf/tests:components_lock_test //esp_idf/tests:managed_components_need_sdkconfig_test --test_output=errors` → `Executed 2 out of 2 tests: 2 fail locally.`
  - `components_lock_test` (`esp_idf/tests/components_lock_test.bzl:32`) — `Expected "["espressif/led_strip"]", but got "[]"` (the `parse_dependencies_lock` stub)
  - `managed_components_need_sdkconfig_test` (`esp_idf/tests/firmware_analysis_test.bzl:7`) — `Expected failure of target_under_test, but found success` (Review Focus 5: the prebuilt rule does not check yet)
- `cd examples/components && bazel test //... --keep_going --test_output=errors`:
  - `components_src` does not analyse (`examples/components/BUILD.bazel:15`): `no such package '@@bazel_esp_idf++esp_idf+idf_components//espressif__led_strip'` — the hub is an empty placeholder, so `components_src_symbols_test`, `managed_led_strip_symbols_test`, `partition_table_test` and `boot_test` are not built;
  - `components_pre_symbols_test` — `not an ELF file: ./components_pre.elf` (`Executed 1 out of 1 test: 1 fails locally.`).
- Edge cases: the lock parser leaves out the `idf` entry and names the repo `espressif__led_strip`;
  Review Focus 5's message must contain both "managed_components work on the source path only" and "add an sdkconfig".
- `bazel build //...` in the root passes with the stubs.
**After:** all 7 tests pass; `bazel build //...` in the root stays green. Re-run 2026-12-19 at the
end of the Green row (`2ec8b4a` + format fixes): root `bazel --nohome_rc build //...` passes,
`bazel --nohome_rc test //...` passes (12/12), `tests/run_examples.sh components` passes (5/5) and
`tests/run_examples.sh hello_esp32` passes (10/10 — the shared rule code `project.bzl` and
`prebuilt_build.bzl` did not move the defaults).

## Testing Plan

### Testing Strategy

**The PR's tests**: `bazel test //esp_idf/...` (the touched root packages) and
`tests/run_examples.sh components`. The change edits shared rule code (`project.bzl`,
`prebuilt_build.bzl`), so also `tests/run_examples.sh hello_esp32` — it exercises both paths with
no components and no `partitions`, the default that must not move.

**Primary test approach:** an example workspace, because only a real IDF build proves the
generated `idf_component_register` and the managed component tree; an analysis test for the
refusal; a unit test for the lock parser.

### Testing Options Analysis

#### Option 1: Example workspace `examples/components` (chosen)
**Test level**: Example workspace
**Scope**: local component on both paths; managed `led_strip` on the source path; custom
partition table; boot on esp32.
**Assertions**:
- `blink_led` symbol defined in both ELFs; `led_strip_new_rmt_device` defined in the source ELF
- the decoded partition table has a `factory` app partition of size `0x200000`
- QEMU UART shows the app's own log line after `Calling app_main()`

#### Option 2: Analysis test (RF5)
**Test level**: Analysis test, `analysistest` with `expect_failure = True`
**Scope**: the refusal message for managed components without `sdkconfig`.

#### Option 3: Unit test (lock parser)
**Test level**: Starlark unit test (`bazel_skylib` `unittest`) on a fixture lock — name, version,
URL, hash per component; the `idf` pseudo-dependency is skipped; a component with no hash fails.

### Testing Principles Applied

- Hermetic: the example's repos are pinned by hash; build actions run with
  `IDF_COMPONENT_MANAGER=0`.
- Strong assertions: symbols and decoded table fields, not only "built".

## Acceptance Tests

- **Analysis test**: `//esp_idf/tests:managed_components_need_sdkconfig_test` — a firmware with
  no `sdkconfig` and one managed component fails in analysis with `add an sdkconfig` (Review Focus 5)
- **Unit test**: `//esp_idf/tests:components_lock_test` — `parse_dependencies_lock` on
  the inline fixture lock in `esp_idf/tests/components_lock_test.bzl`
- **Example**: `examples/components` `//:components_src_symbols_test` — `blink_led_init`,
  `app_main` defined in the source-path ELF
- **Example**: `examples/components` `//:components_pre_symbols_test` — the same symbols in the
  prebuilt-path ELF
- **Example**: `examples/components` `//:managed_led_strip_symbols_test` —
  `led_strip_new_rmt_device` defined in the source-path ELF
- **Example**: `examples/components` `//:partition_table_test` — `gen_esp32part` decodes the
  table; `factory` app at `0x10000`, size `0x200000`
- **Example**: `examples/components` `//:boot_test` — esp32 boots in QEMU and prints the
  component's log line

## Technical Debt & Production Readiness

- The lock refresh needs network and the registry: it is a `bazel run` developer command, never a
  test or a build action, and it is not run in CI.
- Only registry components (`source.type: service`) are supported in a lock; git and path
  sources fail with a clear message. A later node can add them.

## Decisions & Trade-offs

- **Red step (pass 2), decided without review:** `bazel_skylib` is no longer a dev dependency of the
  root: consumers load the `//esp_idf` package for `:update_components`, and that package holds n2's
  skylib `chips_test`. It is already in the module graph through `bazel_cc_hermetic`, so no new
  dependency. The unit test is `//esp_idf/tests:components_lock_test` with an inline fixture lock
  (a Starlark unit test cannot read a file); Review Focus 5 is
  `//esp_idf/tests:managed_components_need_sdkconfig_test` in a new `firmware_analysis_test.bzl`.
  `examples/components` pins `espressif/led_strip` 3.1.1 with its registry `component_hash`
  (`027f68f2…fce9`, read from the component registry API on 2026-12-19).
- **Green: the extension takes a `sha256s` attribute, decided without review.** The lock's
  `component_hash` is the Component Manager's *directory* hash (sha256 over each file's path and
  content hash), not the registry archive's sha256 — a Bazel repository rule cannot recompute it.
  AGENTS.md requires every downloaded archive to be pinned, so the tag grew
  `sha256s = {"espressif/led_strip": "47dc5e64…"}` (the archive's sha256, read once from the
  registry). The repository rule cross-checks the registry's API record for the locked version
  against the lock's `component_hash` before downloading, so the lock, the registry and the pinned
  archive bytes all agree. A locked component without a recorded sha256 fails with a message
  naming it — never silently downloaded.
- **Green: the example's `bazel_cc_hermetic` pin is `b7d08c0`, decided without review.** The red
  step inherited `c924475` from pr-7's line; that tree's `cc` extension refuses cc tags from a
  non-root module, so the example workspace did not even load. `b7d08c0` is the pin every other
  example and the root use (the H1 library-module registration merge commit).
- **Green: the example's MODULE registers what every consumer workspace needs, decided without
  review.** The red step's MODULE had only the deps and the `components` tag; the Python
  toolchain, the rules_foreign_cc tools tags and the cc toolchains were unregistered, which broke
  `idf_python`'s wheel resolution and the pinned cmake. Mirrors `hello_esp32`'s MODULE.
- **Green: the RF5 test firmware gained a minimal `app_main`, decided without review.** The red
  step's `srcs = []` assumed the prebuilt path's stub; this branch's base has the real prebuilt
  link (pr-6 green), and the analysistest's mutated build links the app, which the libs' startup
  task fails without `app_main`. `esp_idf/tests/testdata/fake_app_main.c` (4 lines) answers it.
- **Green: the lock was regenerated with `bazel run //esp_idf:update_components`.**
  `examples/components/dependencies.lock` now carries the `manifest_hash`, lock format 3.0.0 and
  the Component Manager's refreshed metadata — the same led_strip 3.1.1 (`component_hash` and
  archive unchanged), and all 5 example tests pass against it.
- **Complexity 5 is a boundary warning.** Components, managed components and partitions share one
  seam: what goes into the CMake project tree and the prebuilt link besides `main`. Splitting them
  would make two nodes edit `project.bzl` and the macro back to back. Kept as one node; the
  example proves all three together.
- **The RF5 check lives in the prebuilt rule's analysis phase**, not in the macro: a macro
  `fail()` is a loading error that `analysistest` cannot assert.
- **The extension reads the lock, it does not resolve.** Version resolution stays in the
  Component Manager (`update_components`), so the build is a pure function of the lock.
- **Registry archives are pinned by the lock's hash**, not new `bazel_dep`s; no new external
  dependency kind is added.

## Inherited Dependencies — do not implement here

| Symbol / module | Owned by | State during this PR's green | What this PR does |
|---|---|---|---|
| `esp_idf_firmware`, `esp_idf_project_tree`, `esp_idf_source_build`, `EspIdfFirmwareInfo`, extension `esp_idf` | n3 | green before this PR's green (wave 6) | adds attributes and the components tree; does not change the source-path contract |
| `esp_idf_prebuilt_build`, `@esp_idf_libs_<chip>` | n6 | green before this PR's green | adds `cc_library` components, `partitions`, the RF5 check |
| `esp_idf_qemu_test` | n4 | green | uses it for `//:boot_test` |
| `CHIPS`, chip toolchains, `idf_python` / `idf_pip` | n2 | green | reads them |

**Greenable independently?** no — needs n6 green first (components on the prebuilt path, and the
prebuilt rule that holds the RF5 check).

## Stack Context

**Stack**: bazel_esp_idf · slug **`#esp-idf`** — this PR is **8 of 10** · [#9](https://github.com/mantasindrasius/bazel-esp-idf/pull/9)
**Branch**: `pr-8-esp-idf` · **Base**: `pr-7-esp-idf` (nominally) · **actual base**: `pr-7-esp-idf`
— rebased at wrap (2026-12-19): this PR's own 6 commits were replayed onto `origin/pr-7-esp-idf`
(94b9320) with `git rebase --onto origin/pr-7-esp-idf b520f94~1` and force-pushed with lease,
resolving `esp_idf/defs.bzl` and `esp_idf/tests/BUILD.bazel` by union (pr-7's flash/monitor
surface + this PR's additions). The earlier sit on pr-6 during green is superseded by this rebase.
**Successor**: `pr-9-esp-idf`. This PR's own GitHub URL is recorded here after submit.
**Kind**: feature · behaviour-adds — the `Type` from the header
**Workflow**: preset `feature` · planned by `/plan-red` · pass-2 = stubs for the owned surface + failing tests — the rows themselves are this changeset's `## Workflow`

Why the boundary falls here: everything a firmware gets besides its `main` sources — user
components, registry components and the partition table — on top of both finished build paths.

### Owned API surface

- `esp_idf_component`, `EspIdfComponentInfo` (`esp_idf/private/component.bzl`, exported from `esp_idf/defs.bzl`)
- `esp_idf_firmware` attributes `components`, `managed_components`, `partitions`
- Extension tag `esp_idf.components(manifest, lock)`, hub `@idf_components`
- `parse_dependencies_lock` (`esp_idf/private/components_lock.bzl`)
- `//esp_idf:update_components`, `esp_idf/private/update_components.sh`
- `examples/components/`

### Green wave

**Wave:** 6 of 8
**Node:** n8
**Concurrent with:** none — this node is alone in its wave
**Blocks:** n9 (its esp32h2 coordinator needs managed components — `esp-zigbee-lib`, `esp-zboss-lib` — and `esp_idf_component`)

Real dependency edges, as opposed to the branch line:

    n1 → n2    n2 → n3, n6    n3 → n4, n5, n6    n4 → n6, n7    n6 → n7, n8    n8 → n9    n1…n9 → n10

### Greenable independently?

**no — blocked by n6** (`pr-6-esp-idf`): `components_pre_symbols_test` and
`managed_components_need_sdkconfig_test` drive n6's prebuilt rule; every example test also drives
n3's source path and `boot_test` drives n4's QEMU test. A test still red for that reason is
blocked-on-n6, not a failure.

### Trunk-merge safety

**When this PR merges alone:** the root build stays green (`bazel build //...`,
`bazel test //esp_idf/...`), and every example stays green (`tests/run_examples.sh hello_esp32`,
`components`, and the others): the new attributes default to empty, so firmwares that do not use
them build exactly as before.

## References

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md)
- PRD: [PRD-2026-12-19-esp-idf-n8-components-partitions.md](./PRD-2026-12-19-esp-idf-n8-components-partitions.md)
