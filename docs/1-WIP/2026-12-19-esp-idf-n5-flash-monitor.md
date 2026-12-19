# Changeset: `bazel run` flash and monitor targets for `esp_idf_firmware`

**Date**: 2026-12-19
**Status**: 🚧 In Progress
**Type**: Feature
**Behaviour**: adds
**Complexity**: 4 — a change to the public rule API (`esp_idf_firmware` gains `<name>.flash` and `<name>.monitor`), two new executable rules and their launchers, tests in the root module and in `examples/hello_esp32`

## Workflow

- [wf 1] ✅ 2026-12-19 `/plan-red` Plan — PRD, changeset, initial discovery · PRD + this file @ `491a85b`
  - [x] Record initial discovery
  - [x] Cross-check docs/todo/ and docs/code-issues/
  - [x] Create/update PRD documentation
  - [x] Create changeset
- [wf 2] ✅ 2026-12-19 `/plan-red` Red — acceptance and failing tests, committed · 3 failing: flash_dry_run_test, monitor_help_test, examples/hello_esp32 :hello_esp32_src_flash_dry_run_test; docs/todo record written — commit 2
  - [x] Build and baseline healthy (Step 7)
  - [x] Create failing acceptance tests
  - [x] Run acceptance tests (verify they fail)
  - [x] TDD Red — write failing unit/integration tests
  - [x] Tests committed with the changeset
- [wf 3] ✅ 2026-12-19 `/green #glm` Green — implement until every red test passes ·
  3/3 green @ this commit — also `bazel --nohome_rc build //...` and `bazel --nohome_rc test //...`
  (8/8) and `BAZEL_STARTUP_OPTS=--nohome_rc tests/run_examples.sh hello_esp32` (6/6, all three
  modes). Rebase note: this branch was rebased onto `origin/pr-3-esp-idf` (n3's green), not
  `origin/pr-4-esp-idf` — pr-4 did not yet carry n3's green at rebase time; see Stack Context.
  - [x] Milestone 1: `esp_idf/private/flash.bzl` `esp_idf_flash(name, firmware)` — an executable rule. Its launcher runs `idf_python -m esptool --chip <chip> write-flash <offset> <file> …` from `EspIdfFirmwareInfo.flash_args`, in ascending offset order, and passes every extra argument through (`bazel run :app.flash -- -p /dev/ttyUSB0`)
  - [x] Milestone 2: the flash launcher accepts `--dry-run`: it prints the esptool command line (one line, the runfiles paths of the files) and runs nothing
  - [x] Milestone 3: `esp_idf/private/flash.bzl` `esp_idf_monitor(name, firmware)` — an executable rule. Its launcher runs `idf_python -m esp_idf_monitor --toolchain-prefix <bundle bin_dir>/<tool_prefix> <elf>` and passes extra arguments through
  - [x] Milestone 4: the `esp_idf_firmware` macro creates `<name>.flash` and `<name>.monitor` for every firmware (the stub step already added the two targets; Green makes them real)
  - [x] Milestone 5: no host Python, no host esptool: the launchers use only `//esp_idf/private:idf_python` and the toolchain bundle from runfiles
  - [x] Acceptance: `//esp_idf/tests:flash_dry_run_test` passes
  - [x] Acceptance: `//esp_idf/tests:monitor_help_test` passes
  - [x] Acceptance: `examples/hello_esp32` `//:hello_esp32_src_flash_dry_run_test` passes (`tests/run_examples.sh hello_esp32`)
- [wf 4] ⬜ `/pr-wrap #glm` Wrap — validate, clean up, verification, docs, then open the PR ready ·
  - [ ] Verification executed — result recorded
  - [ ] `docs/features/flash-and-monitor.md` — create it from the PRD: the two targets, `--dry-run`, the pass-through arguments, what CI proves and what it does not (no hardware)
  - [ ] `docs/architecture.md` — apply the `### Architecture Update`
  - [ ] `README.md` — usage: `bazel run :app.flash -- -p <port>` and `bazel run :app.monitor -- -p <port>`
  - [ ] `docs/changelog/2026-12-19-esp-idf-flash-monitor.md` — write the changelog entry from the PRD
  - [ ] `docs/changesets/2026-12-19-esp-idf-n5-flash-monitor.md` — write the history entry
  - [ ] (optional) `/validate-changes` risk pass — run if the Green row changed n3's macro beyond the two target lines

## Initial Discovery

Full codebase exploration that grounded this plan:
[initial-discovery.md](./2026-12-19-esp-idf-n5-flash-monitor-initial-discovery.md).

State A below is distilled from that file. Do not duplicate grep traces or file dumps here.

## Prerequisites

### Deferred TODOs

*(Scanned `docs/todo/`: empty.)*

### Code Issues

*(Scanned `docs/code-issues/`: empty — nobody has analysed this repo's code yet. This node adds a
new file, `esp_idf/private/flash.bzl`, and two lines to n3's macro.)*

## Affected Files and Docs

- **Rules**: `esp_idf/private/flash.bzl` (new) — `esp_idf_flash`, `esp_idf_monitor`
  - `esp_idf/private/flash.sh.tpl`, `esp_idf/private/monitor.sh.tpl` (new) — the launchers
  - `esp_idf/defs.bzl` — the `esp_idf_firmware` macro creates `<name>.flash` and `<name>.monitor`
  - `esp_idf/private/BUILD.bazel` — exports the launcher templates
- **Tests**: `esp_idf/tests/BUILD.bazel` — `flash_dry_run_test`, `monitor_help_test`;
  `esp_idf/tests/flash_dry_run_test.sh`, `esp_idf/tests/monitor_help_test.sh` (new)
- **Examples**: `examples/hello_esp32/BUILD.bazel` — `hello_esp32_src_flash_dry_run_test`;
  `examples/hello_esp32/tests/flash_dry_run.sh` (new)
- **Records** (commit 2): `docs/todo/2026-12-19-esp-idf-real-device-flash-check.md` (Future enhancement)
- **Docs** (at wrap): `docs/features/flash-and-monitor.md` (new), `docs/architecture.md`,
  `README.md`, `docs/changelog/…`, `docs/changesets/…`

## Related Feature Documentation

- PRD: [PRD-2026-12-19-esp-idf-n5-flash-monitor.md](./PRD-2026-12-19-esp-idf-n5-flash-monitor.md)
- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md) G7, §5 (`EspIdfFirmwareInfo`), §6
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md) node E8

## Summary

Every `esp_idf_firmware` gets two `bazel run` targets. `<name>.flash` writes the firmware to a
device with the hermetic esptool. `<name>.monitor` opens the serial monitor with the hermetic
esp-idf-monitor, which decodes addresses with the chip's own toolchain.

## Background

Design goal G7 asks for flash and monitor through the hermetic esptool and esp-idf-monitor. The
reference (`@wix/maker-esp-idf`) runs `idf.py flash monitor` with the host Python. Here both tools
come from the `idf_pip` lock (n2) through `//esp_idf/private:idf_python`, and the firmware files and
their offsets come from `EspIdfFirmwareInfo` (n3). CI has no hardware, so the proof is a
`--dry-run` of the exact esptool command.

## Scope

- **Rules**: `esp_idf_flash`, `esp_idf_monitor`; the macro adds `<name>.flash` and `<name>.monitor`
- **Launchers**: `--dry-run` on the flash launcher; extra arguments pass through on both
- **Testing**: two root tests on a fake firmware; one example test through the macro
- **Docs**: `docs/features/flash-and-monitor.md` at wrap

## Technical Changes

### State A (Current)

When this node's Green runs (n2 and n3 green):

- `//esp_idf/private:idf_python` (n2) runs `-m esptool …` and `-m esp_idf_monitor …` from the
  `idf_pip` lock.
- `esp_idf_firmware` (n3, source path) returns `EspIdfFirmwareInfo(chip, elf, app_bin,
  bootloader_bin, partition_table_bin, flash_args)`; `flash_args` is a dict of integer offset →
  `File` (`0x1000` bootloader, `0x8000` partition table, `0x10000` app for esp32).
- `esp_idf_toolchain_bundle(chip)` (n3) returns `EspIdfToolchainBundleInfo(bin_dir, tool_prefix)`.
- `esp_idf/tests/fake_firmware.bzl` (n4, test helper) returns `EspIdfFirmwareInfo` from tiny
  checked-in files.
- No firmware has a `bazel run` target.

### State B (Target)

- `bazel run //:app.flash -- -p /dev/ttyUSB0` runs
  `idf_python -m esptool --chip esp32 write-flash 0x1000 <bootloader.bin> 0x8000 <partition-table.bin> 0x10000 <app.bin> -p /dev/ttyUSB0`.
- `bazel run //:app.flash -- --dry-run` prints that command and exits 0 without running it.
- `bazel run //:app.monitor -- -p /dev/ttyUSB0` runs
  `idf_python -m esp_idf_monitor --toolchain-prefix <bin_dir>/xtensa-esp32-elf- -p /dev/ttyUSB0 <app.elf>`.
- Every `esp_idf_firmware(name = "app", …)` creates `:app.flash` and `:app.monitor`.

### Delta (What's Changing)

#### `esp_idf/private/flash.bzl`
- **API**: `esp_idf_flash(name, firmware)` and `esp_idf_monitor(name, firmware)`, both `executable = True`.
- **Implementation**: expand a launcher template with the chip, the ordered offset/file pairs
  (runfiles paths), the `idf_python` runfiles path, and for the monitor the bundle's `bin_dir` and
  `tool_prefix`. Runfiles: the firmware files, `idf_python`, the toolchain bundle files.

#### `esp_idf/private/flash.sh.tpl`, `esp_idf/private/monitor.sh.tpl`
- POSIX `sh`. The flash launcher scans its arguments for `--dry-run`, removes it, and either prints
  or `exec`s the esptool command.

#### `esp_idf/defs.bzl`
- **Integration**: the macro calls `esp_idf_flash(name = name + ".flash", firmware = ":" + name)`
  and `esp_idf_monitor(name = name + ".monitor", …)`. The stub step adds these two calls (to the
  stub rules); Green does not change them.

### Architecture Update

- **Doc:** `docs/architecture.md` — section "Firmware outputs"
- **Update:** flash and monitor are separate executable rules that read only `EspIdfFirmwareInfo`
  (and, for the monitor, the chip's toolchain bundle); they never rebuild or inspect the firmware
  path (prebuilt or source).

## Verification

**Method:** V1, fail→pass — the dry-run and help tests below.
**Command:** `bazel test //esp_idf/tests:flash_dry_run_test //esp_idf/tests:monitor_help_test` in
the root; `tests/run_examples.sh hello_esp32` (it runs `//:hello_esp32_src_flash_dry_run_test`).
**Before:** recorded 2026-12-19, commit 2. Baseline on this branch before the red step: root
`bazel build //...` passes; the tests n2–n4 own fail for their own reasons (inherited).

- `bazel test //esp_idf/tests:flash_dry_run_test //esp_idf/tests:monitor_help_test --test_output=errors` → `Executed 2 out of 2 tests: 2 fail locally.`
  - `flash_dry_run_test` (`tests/checks/flash_dry_run.sh:7`) — `FAIL: --dry-run exited non-zero: esp_idf_flash: not implemented (TODO(pr-5))`
  - `monitor_help_test` (`esp_idf/tests/monitor_help_test.sh:5`) — `FAIL: --help exited non-zero: esp_idf_monitor: not implemented (TODO(pr-5))`
- `cd examples/hello_esp32 && bazel test //:hello_esp32_src_flash_dry_run_test` (`examples/hello_esp32/BUILD.bazel:100`) → the same `esp_idf_flash` stub message, `1 fails locally`.
- Edge case in the dry-run check: `-p /dev/ttyUSB0` must come through after the files, and the
  offsets must be the chip's (`0x1000`, `0x8000`, `0x10000` for esp32).
- `bazel build //...` in the root passes with the stubs (`:<name>.flash` and `:<name>.monitor` exist).
**After:** all three tests pass.

What a higher rung would need: a real device on the CI runner. The developer settled "no V4 nodes"
for this stack, so real-device flashing is not part of this node's proof (see Decisions).

## Testing Plan

### Testing Strategy

**The PR's tests**: `bazel test //esp_idf/...` (the touched root packages) and
`tests/run_examples.sh hello_esp32` (the example whose macro gains the targets).

**Primary test approach:** root-module `sh_test`s on a fake firmware. They check the launcher
logic (offsets, files, chip, pass-through) without a real ESP-IDF build. One example test proves
the macro wiring on a real firmware.

### Testing Options Analysis

#### Option 1: Dry-run of the launcher (chosen)
**Test level**: Root-module test + one example test
**Scope**: chip name, offset order, file paths, `write-flash` spelling, extra-argument pass-through,
`--dry-run` removed from the forwarded arguments, the monitor's `--toolchain-prefix`.
**Assertions**:
- the printed command contains `-m esptool --chip esp32 write-flash 0x1000 ` then the bootloader,
  `0x8000 ` then the partition table, `0x10000 ` then the app, in that order;
- `-p /dev/ttyUSB0` appears after the files; `--dry-run` does not appear;
- each named file exists in runfiles;
- `.monitor --help` exits 0 and prints the esp-idf-monitor usage.
**Implementation location**: `esp_idf/tests/BUILD.bazel`, `examples/hello_esp32/BUILD.bazel`

#### Option 2: Real-device flash (V4)
**Trade-offs**: proves the serial path, but needs hardware and the developer's consent. Not
planned (Decisions).

### Testing Principles Applied

- Strong assertions: the exact command, not only an exit code.
- Hermetic: the launcher uses `idf_python` from runfiles; the test fails if `python3` on `PATH`
  would be needed (the test runs with the sandbox `PATH`).

## Acceptance Tests

- **Root-module test**: `//esp_idf/tests:flash_dry_run_test` — fake esp32 firmware (`fake_esp_idf_firmware`
  from n4); `--dry-run -p /dev/ttyUSB0` prints `--chip esp32 write-flash` with 0x1000 bootloader,
  0x8000 partition table, 0x10000 app, then `-p /dev/ttyUSB0`
- **Root-module test**: `//esp_idf/tests:monitor_help_test` — the fake firmware's monitor launcher
  with `--help` exits 0
- **Example**: `examples/hello_esp32` `//:hello_esp32_src_flash_dry_run_test` — `:hello_esp32_src.flash --dry-run`
  through the macro names the real `hello_esp32_src` files

## Technical Debt & Production Readiness

- No CI proof against a real serial device. Recorded as a Future enhancement
  (`docs/todo/2026-12-19-esp-idf-real-device-flash-check.md`, written with commit 2).
- The flash command uses esptool's defaults for baud rate and flash mode; a consumer overrides
  them with pass-through arguments.

## Decisions & Trade-offs

- **Red step (pass 2), decided without review:** the macro creates `:<name>.flash` and
  `:<name>.monitor` now (n5-owned targets in n3's macro), with stub launchers that exit 1. The
  dry-run check is `tests/checks/flash_dry_run.sh`, shared by the root test and the example: a
  consumer cannot load `//esp_idf/tests` (it loads `bazel_skylib`, a dev dependency of the root).
  The check expects the launcher to print `… -m esptool --chip <chip> write-flash …`, so the
  printed command is the one it runs. Real-device flashing is recorded as
  `docs/todo/2026-12-19-esp-idf-real-device-flash-check.md` (Future enhancement).
- **The `.flash` and `.monitor` targets are this node's surface inside n3's macro.** The macro is
  n3's file; the two generated targets are n5's API. The stub step adds the two calls to the stub
  rules, so the example test can name `:hello_esp32_src.flash` without a loading error. n5 never
  changes the macro's signature or its other targets.
- **No V4.** The developer settled "no V4 nodes" for this stack. The node reaches V1 for everything
  but the serial link itself. Real-device flashing is a Future enhancement in `docs/todo/`.
- **The root tests use a fake firmware** (n4's test helper) so they check the launcher logic
  without a 60-second ESP-IDF build; the example test covers the macro wiring on a real build.
- **esptool v5 spelling**: `write-flash` (the lock pins esptool v5; the old `write_flash` alias is
  not used).
- **Green, decided without review:** the monitor rule takes the chip's toolchain bundle through an
  optional `toolchain_bundle` attribute (`esp_idf/private/flash.bzl`); the macro passes its
  `<name>_toolchain_bundle`. A monitor without a bundle (the fake-firmware test stand-ins) omits
  `--toolchain-prefix` — esp_idf_monitor's `--help` needs no toolchain, and only the test
  stand-ins are created without one. The launchers are the two templates expanded with
  `ctx.actions.expand_template`; the fixed arguments are baked in with the files' runfiles paths.

## Inherited Dependencies — do not implement here

| Symbol / module | Owned by | State during this PR's green | What this PR does |
|---|---|---|---|
| `//esp_idf/private:idf_python` | n2 | green (wave 2) | the launchers run it from runfiles |
| `CHIPS[chip].tool_prefix` | n2 | green | the monitor's `--toolchain-prefix` |
| `EspIdfFirmwareInfo` (`esp_idf/private/providers.bzl`) | n3 | green (wave 3) | reads `chip`, `elf`, `flash_args` |
| `esp_idf_toolchain_bundle`, `EspIdfToolchainBundleInfo` | n3 | green | the monitor reads `bin_dir`, `tool_prefix` |
| `esp_idf_firmware` macro (`esp_idf/defs.bzl`) | n3 | green | adds two target calls only |
| `fake_esp_idf_firmware` (`esp_idf/tests/fake_firmware.bzl`) | n4 | test helper, committed in n4's red; vendored here verbatim while this branch sits on pr-3 | the root tests use it; it is test code, not behaviour |

**Greenable independently?** no — needs n3 green first (the example test builds the real
`hello_esp32_src`, and the launchers read n3's provider and toolchain bundle).

## Stack Context

**Stack**: bazel_esp_idf · slug **`#esp-idf`** — this PR is **5 of 10** · [#6](https://github.com/mantasindrasius/bazel-esp-idf/pull/6)
**Branch**: `pr-5-esp-idf` · **Base**: `pr-4-esp-idf` — **temporarily sitting on `pr-3-esp-idf`**:
at this node's Green rebase (2026-12-19) `origin/pr-4-esp-idf` did not yet carry n3's green (no
`feat(firmware): the source path`), so per the stack pre-run this branch was rebased onto
`origin/pr-3-esp-idf` (`1840480`) instead. n4's QEMU files (`qemu_test.bzl`, the QEMU tests, the
`boot_test`) are therefore absent here and were **not** touched; n4's fake-firmware test blobs
(`fake_firmware.bzl`, `testdata/fake.bin`, `testdata/fake.elf`) are vendored here **verbatim**
(identical blobs) because this node's root tests need them — when the cascade rebase restores pr-4
underneath, the add/add with identical content resolves cleanly. The cascade restores the order.
**Successor**: `pr-6-esp-idf`. This PR's own GitHub URL is recorded here after submit.
**Kind**: feature · behaviour-adds — the `Type` from the header
**Workflow**: preset `feature` · planned by `/plan-red` · pass-2 = stubs for the owned surface + failing tests — the rows themselves are this changeset's `## Workflow`

Why the boundary falls here: flash and monitor read only `EspIdfFirmwareInfo`, so they are a
consumer of the firmware rules and need nothing from QEMU or the prebuilt path.

### Owned API surface

- `esp_idf/private/flash.bzl`: `esp_idf_flash`, `esp_idf_monitor`
- `esp_idf/private/flash.sh.tpl`, `esp_idf/private/monitor.sh.tpl`
- The generated targets `<name>.flash` and `<name>.monitor` of every `esp_idf_firmware`

### Green wave

**Wave:** 4 of 8
**Node:** n5
**Concurrent with:** n4
**Blocks:** n10 (its 3-host matrix and parity run every example, this node's tests included)

Real dependency edges, as opposed to the branch line:

    n1 → n2    n2 → n3, n6    n3 → n4, n5, n6    n4 → n6, n7    n6 → n7, n8    n8 → n9    n1…n9 → n10

### Greenable independently?

**no — blocked by n3** (`pr-3-esp-idf`): `//:hello_esp32_src_flash_dry_run_test` builds the real
`hello_esp32_src`, and both launchers read n3's `EspIdfFirmwareInfo` and toolchain bundle. A test
still red for that reason is blocked-on-n3, not a failure.

### Trunk-merge safety

**When this PR merges alone:** the root build works (`bazel build //...`, `bazel test //esp_idf/...`)
and every example stays green (`tests/run_examples.sh hello_esp32`, `esp_idf_legacy`). The new
targets are executable rules that build only when a user runs them; nothing else depends on them.

## References

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md) node E8
- PRD: [PRD-2026-12-19-esp-idf-n5-flash-monitor.md](./PRD-2026-12-19-esp-idf-n5-flash-monitor.md)
