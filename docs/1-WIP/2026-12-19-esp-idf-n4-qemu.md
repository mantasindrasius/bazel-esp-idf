# Changeset: QEMU built from source and `esp_idf_qemu_test` — firmware boots in CI

**Date**: 2026-12-19
**Status**: 🚧 In Progress
**Type**: Feature
**Behaviour**: adds
**Complexity**: 5 — new archives (Espressif QEMU source, glib, pixman, zlib, maybe libgcrypt) built with `rules_foreign_cc` on two host platforms, a new public test rule, a design the changeset records as unsettled until its first milestone (the hermetic-dependency spike)

## Workflow

- [wf 1] ✅ 2026-12-19 `/plan-red` Plan — PRD, changeset, initial discovery · PRD + this file @ `5374d6a`
  - [x] Record initial discovery
  - [x] Cross-check docs/todo/ and docs/code-issues/
  - [x] Create/update PRD documentation
  - [x] Create changeset
- [wf 2] ✅ 2026-12-19 `/plan-red` Red — acceptance and failing tests, committed · 4 failing: 3 root tests (runner, unsupported chip, QEMU machines) and examples/hello_esp32 :boot_test — commit 2
  - [x] Build and baseline healthy (Step 7)
  - [x] Create failing acceptance tests
  - [x] Run acceptance tests (verify they fail)
  - [x] TDD Red — write failing unit/integration tests
  - [x] Tests committed with the changeset
- [wf 3] ✅ 2026-12-19 `/green #glm` Green — implement until every red test passes · 4/4 green @ `d6bb81fa4ff6`
  - [x] If a QEMU dependency (glib, pixman, zlib, libgcrypt) cannot be built hermetically on Linux x86_64 or macOS arm64, halt this row ⛔ for the developer — never host libraries, never the prebuilt Espressif QEMU. *(None halted: every dependency is built from pinned sources; see the spike outcome in `## Decisions & Trade-offs`.)*
  - [x] Milestone 1 (spike): build Espressif QEMU `esp-develop-9.2.2-20260417` with `rules_foreign_cc` on the zig host toolchain, `--target-list=xtensa-softmmu,riscv32-softmmu`, SDL, audio, slirp, gtk, vnc and opengl off; glib, pixman, zlib from pinned sources (meson wraps with hashes, or BCR modules); find out whether the esp32 machine needs libgcrypt and build it if so. Prove it on Linux x86_64 locally and on macOS arm64 through `#forcebuild`. Record the dependency list and where each comes from in `## Decisions & Trade-offs` *(Linux x86_64 proven; the `#forcebuild` proof of macOS arm64 is posted on the PR and tracked under the Wrap row's checks)*
  - [x] Milestone 2: `esp_idf/qemu/` — repos (every archive pinned with sha256) and `//esp_idf/qemu:qemu_system_xtensa`, `//esp_idf/qemu:qemu_system_riscv32`
  - [x] Milestone 3: `esp_idf/private/qemu_runner.py` — merges the flash image (`idf_python -m esptool merge-bin --fill-flash-size 4MB` with `flash_args`), runs `qemu-system-<arch> -nographic -machine <qemu_machine> -drive file=…,if=mtd,format=raw -nic none`, reads the UART, passes when every `expect` string appears in order before `timeout_s`, kills QEMU, prints the UART log on failure
  - [x] Milestone 4: `esp_idf/private/qemu_test.bzl` — `esp_idf_qemu_test(name, firmware, expect, timeout_s = 30)`; picks the QEMU binary from `CHIPS[chip].arch`; fails at analysis for a chip with `qemu_machine = None` with a message that names the chip; exported from `esp_idf/defs.bzl`
  - [x] Milestone 5: `examples/hello_esp32:boot_test`
  - [x] Acceptance: `//esp_idf/private:qemu_runner_test` passes
  - [x] Acceptance: `//esp_idf/tests:qemu_test_unsupported_chip_test` passes
  - [x] Acceptance: `//esp_idf/qemu:qemu_machines_test` passes (Linux x86_64 and macOS arm64)
  - [x] Acceptance: `examples/hello_esp32` `//:boot_test` passes
- [wf 4] ⬜ `/pr-wrap #glm` Wrap — validate, clean up, verification, docs, then open the PR ready ·
  - [ ] Verification executed — result recorded
  - [ ] `docs/features/qemu-tests.md` — create it from the PRD: `esp_idf_qemu_test`, supported chips, what a failure prints
  - [ ] `docs/architecture.md` — apply the `### Architecture Update`
  - [ ] `README.md` — a boot-test example next to the firmware example
  - [ ] `docs/changelog/2026-12-19-esp-idf-qemu.md` — the PRD's changelog entry
  - [ ] `docs/changesets/2026-12-19-esp-idf-n4-qemu.md` — the history entry
  - [ ] (optional) `/validate-changes` risk pass — run if the Green row touched files outside `## Affected Files and Docs`

## Initial Discovery

Full codebase exploration that grounded this plan:
[initial-discovery.md](./2026-12-19-esp-idf-n4-qemu-initial-discovery.md).

State A below is distilled from that file. Do not duplicate grep traces or file dumps here.

## Prerequisites

### Deferred TODOs

*(Scanned `docs/todo/`: empty.)*

### Code Issues

*(Scanned `docs/code-issues/`: empty.)*

## Affected Files and Docs

- **QEMU build**: `esp_idf/qemu/` (new: repo rules, BUILD files, pinned dependency sources)
- **Root module**: `MODULE.bazel` — the QEMU and dependency repos (through the `esp_idf` extension or BCR `bazel_dep`s)
- **Rules**: `esp_idf/private/qemu_test.bzl`, `esp_idf/private/qemu_runner.py` (new); `esp_idf/defs.bzl` (export)
- **Tests**: `esp_idf/private/qemu_runner_test.sh` + a fake emulator script; `esp_idf/tests/fake_firmware.bzl`, `esp_idf/tests/BUILD.bazel` (new; the helper is reused by n5); `esp_idf/qemu/qemu_machines_test.sh`
- **Examples**: `examples/hello_esp32/BUILD.bazel` — `boot_test`
- **Docs** (at wrap): `docs/features/qemu-tests.md` (new), `docs/architecture.md`, `README.md`, history entries

## Related Feature Documentation

- PRD: [PRD-2026-12-19-esp-idf-n4-qemu.md](./PRD-2026-12-19-esp-idf-n4-qemu.md)
- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md) §8, §9
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md) node E4

## Summary

Espressif's QEMU fork is built from source with hermetic dependencies, for xtensa and riscv32.
`esp_idf_qemu_test(name, firmware, expect, timeout_s)` boots any `EspIdfFirmwareInfo` firmware in
it and passes when the expected UART lines appear in order. esp32 and esp32c3 are supported;
esp32c6 and esp32h2 fail at analysis.

## Background

Design G12: PR checks must prove the firmware boots. The prebuilt Espressif QEMU loads 14+ host
shared libraries (SDL2, slirp, pulseaudio, sndfile, FLAC, vorbis, …); the spike needed all of them
(§8). So QEMU is built from source on the zig host toolchain. Its dependencies (glib, pixman, zlib,
maybe libgcrypt) are the risk the design names.

## Scope

- **QEMU**: `esp-develop-9.2.2-20260417`, xtensa + riscv32 softmmu, minimal features, built from source
- **Rule**: `esp_idf_qemu_test` and its runner
- **Examples**: `examples/hello_esp32:boot_test`
- **Testing**: 3 root tests, 1 example test
- **Docs**: `docs/features/qemu-tests.md`, `docs/architecture.md`, `README.md` at wrap

## Technical Changes

### State A (Current)

- After n3's Green: `esp_idf_firmware` (source path) returns `EspIdfFirmwareInfo`;
  `examples/hello_esp32:hello_esp32_src` is a real esp32 firmware; n2's zig host toolchains,
  `rules_foreign_cc` tools and `idf_python` (with esptool) exist; `CHIPS[chip].qemu_machine` is
  `"esp32"`, `"esp32c3"` or `None`.
- No QEMU in the module.

### State B (Target)

- `//esp_idf/qemu:qemu_system_xtensa` and `:qemu_system_riscv32`: QEMU binaries built from the
  pinned Espressif source with `--target-list=xtensa-softmmu,riscv32-softmmu`, no SDL, audio,
  slirp, gtk, vnc or opengl; dependencies built from pinned sources; no host library linked (the
  binary loads only the host libc / libSystem).
- `esp_idf_qemu_test(name, firmware, expect: list[str], timeout_s: int = 30)`:
  1. merges `flash_args` into one 4 MB image (`esptool merge-bin --fill-flash-size 4MB`);
  2. runs `qemu-system-<arch> -nographic -machine <qemu_machine> -drive
     file=<image>,if=mtd,format=raw -nic none`;
  3. passes when each `expect` string appears on the UART, in order, before the timeout; else fails
     and prints the UART log.
- A firmware whose chip has `qemu_machine = None` → analysis error naming the chip.

### Delta (What's Changing)

#### `esp_idf/qemu/`
- **Implementation**: QEMU and its dependency builds.

#### `esp_idf/private/qemu_test.bzl`, `esp_idf/private/qemu_runner.py`, `esp_idf/defs.bzl`
- **API**: `esp_idf_qemu_test`.

#### `esp_idf/tests/fake_firmware.bzl`
- **Test helper**: `fake_esp_idf_firmware(name, chip)` returns `EspIdfFirmwareInfo` from tiny
  checked-in files; used by the analysis test here and by n5.

#### `examples/hello_esp32/BUILD.bazel`
- **Integration**: `boot_test` on `:hello_esp32_src`.

### Architecture Update

- **Doc:** `docs/architecture.md` — new section "QEMU"
- **Update:** QEMU is built from source on the host toolchain (why: the prebuilt needs host
  libraries); where each dependency comes from; `esp_idf_qemu_test` reads only
  `EspIdfFirmwareInfo` and `CHIPS`.

## Verification

**Method:** V1 fail→pass — 3 root tests and 1 example test.
**Command:** `bazel test //esp_idf/...`; `tests/run_examples.sh hello_esp32`; on macOS arm64 the
CI run started by `#forcebuild`.
**Before:** recorded 2026-12-19, commit 2. Baseline on this branch before the red step: root
`bazel build //...` passes; the tests n2 and n3 own fail for their own reasons (inherited).

- `bazel test //esp_idf/private:qemu_runner_test //esp_idf/tests:qemu_test_unsupported_chip_test //esp_idf/qemu:qemu_machines_test --test_output=errors` → `Executed 3 out of 3 tests: 3 fail locally.`
  - `qemu_runner_test` (`esp_idf/private/qemu_runner_test.sh:12`) — `FAIL: the ordered expects did not pass: idf_python: not implemented (TODO(pr-2))`; after n2's Green row the `qemu_runner.py` stub (`TODO(pr-4)`) fails it.
  - `qemu_test_unsupported_chip_test` (`esp_idf/tests/qemu_test_analysis_test.bzl:7`) — `Expected failure of target_under_test, but found success` (the stub rule does not check `qemu_machine`).
  - `qemu_machines_test` (`esp_idf/qemu/qemu_machines_test.sh:8`) — `FAIL: esp_idf/qemu/qemu_system_xtensa --version exited non-zero: qemu-system: not implemented (TODO(pr-4))`
- `cd examples/hello_esp32 && bazel test //:boot_test` (`examples/hello_esp32/BUILD.bazel:89`) → `esp_idf_qemu_test: not implemented (TODO(pr-4))`, `1 fails locally`.
- Edge cases in `qemu_runner_test`: a missing expect must fail within the timeout, name the missing text and print the UART log; expects out of order must fail; the fake QEMU rejects a command line without `-nographic`, `-nic none` or `if=mtd,format=raw`.
- `bazel build //...` in the root passes with the stubs.
**After:** all pass on Linux x86_64; `qemu_machines_test` and `boot_test` also pass on macOS arm64.

## Testing Plan

### Testing Strategy

**The PR's tests**: `bazel test //esp_idf/...`; `tests/run_examples.sh hello_esp32` (touched).

**Primary test approach:** the runner logic is tested fast and deterministically against a fake
emulator script (like `bazel_cc_hermetic`'s `uart_run_test`); the QEMU build by asking the binaries
for their machines; the whole chain by a real boot in the example.

**Stubs in pass 2.** `esp_idf_qemu_test` returns a test script that exits 1 with "not implemented
(TODO(pr-4))"; `qemu_runner.py` exits 1 the same way; `//esp_idf/qemu:qemu_system_*` are
placeholder scripts. Root `bazel build //...` stays green on stubs.

### Testing Options Analysis

#### Option 1: Fake emulator + machine query + real boot (chosen)
**Test level**: Root-module tests + example workspace
**Assertions**:
- ordered expects all present → pass; one expect never appears → fail within the timeout, and the
  output contains the UART log and the missing expect; expects out of order → fail
- `qemu-system-xtensa -machine help` lists `esp32`; `qemu-system-riscv32 -machine help` lists
  `esp32c3`; `--version` reports 9.2.2
- analysis of `esp_idf_qemu_test` on a fake esp32c6 firmware fails with a message naming `esp32c6`
- `boot_test` sees `ESP-IDF v6.1.1 2nd stage bootloader`, `Calling app_main()`,
  `Hello from bazel_esp_idf`

#### Option 2: Only the real boot
**Trade-offs**: slow and cannot show the failure path deterministically. Kept as the acceptance
test, not the only test.

### Testing Principles Applied

- Hermetic: QEMU and its libraries come from pinned sources; no host library.
- Deterministic: the failure path is tested with a fake emulator, not with a real timeout race.

## Acceptance Tests

- **Root-module test**: `//esp_idf/private:qemu_runner_test`
- **Root-module test**: `//esp_idf/tests:qemu_test_unsupported_chip_test`
- **Root-module test**: `//esp_idf/qemu:qemu_machines_test`
- **Example**: `examples/hello_esp32` `//:boot_test`

## Technical Debt & Production Readiness

- The QEMU build is long cold; it is cached after the first build.
- Linux arm64 is proven only when n10 adds that runner.

## Decisions & Trade-offs

- **Spike outcome (Milestone 1) — the dependency list and where each comes from.** QEMU `esp-develop-9.2.2-20260417` (GitHub tag archive, sha256-pinned) is built by two custom rules on the zig host toolchain (`esp_idf/qemu/build.bzl`): one builds the dependency prefix, one runs QEMU's own configure (its vendored meson 1.5.0 wheel — no separate meson download) and ninja. Every dependency is built from pinned sources with `--default-library=static`; the binaries load only the host libc / libSystem of the zig target. The list:
  - **zlib 1.3.1** (GitHub mirror) + wrapdb's meson patch (both pinned) — pkg-config lookup.
  - **pkgconf 2.3.0** (GitHub) — the pkg-config of every meson setup and of QEMU's configure.
  - **libffi** — gstreamer's meson port (the port glib's own `libffi.wrap` points at; it reports 3.2.9999, glib needs >= 3.0.0). Its `.pc` is written by the build script (the port installs none).
  - **pixman 0.44.2** (cairographics.org) — meson build of its own.
  - **dtc 1.7.0** (GitHub) — only `libfdt`, compiled directly (dtc's own meson build names its shared and static library identically and fails); QEMU's meson finds it with `cc.find_library('fdt')`.
  - **glib 2.84.4** (GitHub mirror) — meson build; pcre2 10.44 (+ wrapdb patch), gvdb and proxy-libintl are overlaid into its `subprojects/` with glib's own pinned revisions; libffi and zlib come through pkg-config.
  - **libgpg-error 1.62 + libgcrypt 1.12.5** (Debian pool copies of the upstream release tarballs, pinned) — **the esp32 machine does need libgcrypt** (its flash-encryption, AES and RSA models `#include <gcrypt.h>`); both are autotools builds driven by rules_foreign_cc's pinned make (`tools.make(mode = "source")`).
  - QEMU's own subprojects: keycodemapdb, berkeley-softfloat-3, berkeley-testfloat-3 (GitHub mirrors at QEMU's pinned revisions; QEMU's `packagefiles` patches applied by the build script).
  - **No host library is linked**: `ldd qemu-system-xtensa` shows only libm/libc/libresolv/libpthread/libdl/librt (the zig glibc target's components).
- **Decided without review (the spike's layout findings, all inside the planned scope):**
  - QEMU's build system is meson (no CMake build exists upstream), so the build is a hermetic meson+ninja action using rules_foreign_cc's pinned ninja rather than a `rules_foreign_cc` rule.
  - `tools.make` switched from `noop` to `mode = "source"` (rules_foreign_cc 0.17 has no binary make): libgpg-error and libgcrypt are autotools builds and need a make. The example workspaces repeat the tools tags from the module, so they pick the same change up.
  - The zig host compiler needs four small wrapper behaviours in the build scripts (drop `-cpp`, drop `-Werror`, answer `-Wl,--version` as lld, add `-x c` to stdin preprocessor probes) and `-UNDEBUG` for QEMU (zig cc defines NDEBUG at -O2; `osdep.h` refuses it).
  - Three patches to the pinned QEMU source, applied by the build script: two `cc.find_library` calls get `dirs:` (the bare calls search only the compiler's own directories, which never contain the prefix), and the slirp `declare_dependency` wrapper is guarded on `slirp_dep.found()` (the fork's wrapper loses the disabled feature's not-found state, which would turn CONFIG_SLIRP on and fail the link).
  - libgcrypt's jitter entropy collector is disabled (`--disable-jent-support`): it insists on -O0, where zig cc's Debug mode references `__ubsan` handlers its runtime does not provide. The esp32 machine uses gcrypt's ciphers and hashes; its RNG paths never run.
- **Red step (pass 2), decided without review:** `:qemu_system_xtensa` and `:qemu_system_riscv32`
  are `sh_binary` stubs that exit 1, so the root `bazel build //...` stays green without any QEMU
  dependency build. The QEMU runner's command line is fixed by its test: `--qemu`, `--machine`,
  `--timeout`, repeated `--flash <offset>=<file>` and `--expect <text>`. `fake_esp_idf_firmware`
  is written for real (test infrastructure n5 reuses): one 64-byte `0xff` image at the chip's
  `bootloader_offset`, `0x8000` and `0x10000`, and a stand-in ELF. The halt condition stays on the
  Green row: a QEMU dependency that cannot be built hermetically halts ⛔, never host libraries.
- **Halt condition (developer's decision, not a deferred answer):** If a QEMU dependency (glib,
  pixman, zlib, libgcrypt) cannot be built hermetically on Linux x86_64 or macOS arm64, halt this
  row ⛔ for the developer — never host libraries, never the prebuilt Espressif QEMU.
- **Complexity 5 — boundary warning, kept.** The spike result decides the dependency layout, so the
  design is unsettled until Milestone 1. The QEMU build and the test rule stay together because the
  rule has no proof without a QEMU.
- **The fake firmware helper lives here** (`esp_idf/tests/fake_firmware.bzl`) because this node
  needs it first; n5 reuses it.

## Inherited Dependencies — do not implement here

| Symbol / module | Owned by | State during this PR's green | What this PR does |
|---|---|---|---|
| `EspIdfFirmwareInfo` | n3 | real after n3's Green | reads `chip`, `flash_args` |
| `esp_idf_firmware`, `examples/hello_esp32:hello_esp32_src` | n3 | real after n3's Green | boots it |
| `esp_idf/defs.bzl` | n3 | real after n3's Green | adds the `esp_idf_qemu_test` export only |
| `CHIPS` (`arch`, `qemu_machine`) | n2 | real | reads them |
| zig host toolchains, `rules_foreign_cc` tools, `idf_python` (esptool) | n2 | real | builds QEMU with them; merges the image |

**Greenable independently?** no — needs n3 green (a real firmware to boot).

## Stack Context

**Stack**: bazel_esp_idf · slug **`#esp-idf`** — this PR is **4 of 10** · [#5](https://github.com/mantasindrasius/bazel-esp-idf/pull/5)
**Branch**: `pr-4-esp-idf` · **Base**: `pr-3-esp-idf`
**Successor**: `pr-5-esp-idf`. This PR's own GitHub URL is recorded here after submit.
**Kind**: feature · behaviour-adds — the `Type` from the header
**Workflow**: preset `feature` · planned by `/plan-red` · pass-2 = stubs for the owned surface + failing tests — the rows themselves are this changeset's `## Workflow`

Why the boundary falls here: the emulator and the one rule that uses it; every boot test of a later
node goes through this surface.

### Owned API surface

- `esp_idf/qemu/` — `//esp_idf/qemu:qemu_system_xtensa`, `//esp_idf/qemu:qemu_system_riscv32`
- `esp_idf_qemu_test` (`esp_idf/private/qemu_test.bzl`, export in `esp_idf/defs.bzl`)
- `esp_idf/private/qemu_runner.py`
- `esp_idf/tests/fake_firmware.bzl` (`fake_esp_idf_firmware`)
- `examples/hello_esp32:boot_test`

### Green wave

**Wave:** 4 of 8
**Node:** n4
**Concurrent with:** n5
**Blocks:** n6 (`boot_test_pre` needs `esp_idf_qemu_test`), n7 (`boot_test` on esp32c3)

Real dependency edges, as opposed to the branch line:

    n1 → n2    n2 → n3, n6    n3 → n4, n5, n6    n4 → n6, n7    n6 → n7, n8    n8 → n9    n1…n9 → n10

### Greenable independently?

**no — blocked by n3** (`pr-3-esp-idf`): `boot_test` boots `:hello_esp32_src`, n3's firmware; the
root tests need n3's `EspIdfFirmwareInfo` (a real provider definition already in n3's stubs). A test
still red for that reason is blocked-on-n3, not a failure.

### Trunk-merge safety

**When this PR merges alone:** `bazel build //...` and `bazel test //...` in the root pass (the
QEMU build is cached in CI); `examples/hello_esp32` stays green with `boot_test` added and passing;
the other examples are unchanged.

## References

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md)
