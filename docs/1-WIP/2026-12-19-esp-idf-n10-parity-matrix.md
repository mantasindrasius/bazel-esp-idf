# Changeset: `idf.py` parity check, Linux CI matrix and hermeticity checks

**Date**: 2026-12-19
**Status**: 🚧 In Progress
**Type**: Infra
**Behaviour**: preserves
**Complexity**: 4 — more than one platform (CI on Linux x86_64 and Linux arm64; macOS arm64 deferred to a follow-up — see `docs/todo/2026-12-20-esp-idf-macos-arm64-qemu-source-build.md`) and a new CI workflow in a foreign container (`espressif/idf:v6.1.1`); no rule code

## Workflow

- [wf 1] ✅ 2026-12-19 `/plan-ft-dev` Plan — changeset with a V3 `## Verification` and its before-state · changeset + discovery @ `1d7ea27`; before-output (1 runner, no parity job, gap test failing) + `tests/compare_parity_test.sh` — commit 2
  - [x] Record initial discovery
  - [x] Cross-check docs/todo/ and docs/code-issues/
  - [x] Create/update PRD documentation — None — Infra, no user-visible behaviour delta
  - [x] Create changeset
  - [x] State A, State B, Delta
  - [x] Milestones and Testing Plan
  - [x] Verification rung chosen — V3, and the before-output recorded
  - [x] Rows and their TODOs written
- [wf 2] ✅ `/green #glm` Implement — the recorded command produces the planned after-state ·
  **Result (resumed 2026-12-20 after the developer answered the halt).** Before the halt:
  1/1 local test green (`tests/compare_parity_test.sh`), root `bazel --nohome_rc build //...`
  and `test //...` green, `tests/run_examples.sh hello_esp32` green (11/11) @ `42bce33`; the CI
  proof halted on two blockers: (1) macOS arm64 jobs red on predecessor-owned defects (run
  50559432382, 19/24 green) — n4's QEMU-from-source build failing on the real macOS arm64
  runner (glib: "No getxattr implementation found in C library or libxattr"; zig-cc:
  "unsupported linker arg: -single_module") and n2/n3's foreign_cc cmake integration inspecting
  archives with `/usr/bin/objdump`, which reads no xtensa ELF on macOS; (2) `parity.yml` red by
  measurement — `app.bin` structurally differs
  (`docs/deferred-answers/2026-12-19-parity-app-bin-differs.md`).
  **Supervisor review — the developer's answer, verbatim:**
  > 1. macOS arm64 leg -> "Fix in #11". Consent to change the merged n2/n3/n4 code in this PR. Fix
  > the QEMU source build on macOS arm64 (glib getxattr detection, zig cc rejecting
  > -single_module) and the foreign_cc archive inspection. The inspection must use a hermetic
  > objdump (the xtensa/riscv toolchain's own objdump, through a Label), never /usr/bin/objdump.
  > No fallback to host tools. Do not drop the macOS leg.
  > 2. Parity -> "Fix rules in #11". The parity gate stays strict (app.bin must be identical). Find
  > the config/define/flag difference in the source-path rules: idf.py keeps
  > _esp_error_check_failed, esp_err_to_name and xPortcheckValidStackMem, and .iram0.text is 0xa8d3
  > against 0x97ff. Likely suspects are NDEBUG/assertion level, CONFIG_COMPILER_OPTIMIZATION_*, the
  > generated sdkconfig defaults, and the link flags (--gc-sections, -ffunction-sections). Fix the
  > rules so the outputs match. Do not loosen compare_parity.sh.
  **Decision:** both fixes happen in this PR (consent to change the merged n2/n3/n4 code).

  **Outcome of the resumed proof (2026-12-20, five CI rounds — the cap): the parity half is DONE
  and proven, the macOS arm64 leg is not.** ✅ Parity: the source-path rules now produce
  byte-identical output (the `CMAKE_BUILD_TYPE` wipe; the idf.py project named after the firmware
  target) — `parity.yml` green with all three images `identical` on every round (runs 50594364958,
  50615075037). ✅ Hermeticity and the whole Linux matrix green. ⛔ macOS arm64: the 5 glib/QEMU
  jobs advance one gap per round and are still red at round 5 (getxattr → `-single_module` →
  `arpa/nameser.h` → `res_query()` → Carbon/Cocoa → `gunixmounts.c`: "No _g_get_unix_mounts()
  implementation for system" — glib's mount-table probes under zig's bundled darwin libc). Each
  gap is a config-probe gap of glib under zig's libc, not a rule defect; the chain does not
  reproduce on Linux. **Options:** a) keep iterating the glib-under-zig header/probe shims
  (the next fix is glib's mount-table probe set — `HAVE_SYS_MOUNT_H`/`getfsstat` — under zig);
  b) scope this PR's matrix to Linux x86_64 + Linux arm64 and track macOS arm64 as a follow-up
  with the shim work done so far (`esp_idf/qemu/build_deps.sh`, commit `fae72db`); c) build QEMU's
  darwin deps against the runner's macOS SDK (host headers — needs an explicit hermeticity
  exception the developer would have to grant).

  **Supervisor review — the developer's answer, verbatim (2026-12-20):**
  > Developer, 2026-12-20: Linux now, macOS follow-up — #11 ships Linux x86_64 + Linux arm64;
  > macOS arm64 moves to a follow-up PR that keeps the shim work and continues without a round
  > cap.
  **Decision:** #11 ships the two Linux hosts; macOS arm64 is deferred to a follow-up PR that
  keeps the shim work on this branch and continues it without a round cap
  (`docs/todo/2026-12-20-esp-idf-macos-arm64-qemu-source-build.md`).

  **Closed ✅ 2026-12-20 (resumed round 1 of the scoped proof) — 17/17 dispatched CI jobs green
  @ `40d5916`: CI run 50620479016 (`gate`, `root` on `ubuntu-latest` and `ubuntu-24.04-arm`,
  `hermeticity` all four steps, `discover`, every `example (<name>)` on both Linux hosts) and
  Parity run 50620459257 (`parity.yml` green — the three images byte-identical, see the
  acceptance items). The Verification after-output (below) matches the planned after-state on
  the shipped runners; macOS arm64 continues in the TODO.
  - [x] Re-record the before-output on the rebased base (n1–n9 green) before any change — `## Verification` **Before** (re-recorded 2026-12-19 after the rebase, see below)
  - [x] `.github/workflows/ci.yml` — `root` and `example` jobs run on a matrix `ubuntu-latest`, `ubuntu-24.04-arm`, `macos-latest`; Bazelisk pinned by sha256 per runner OS/arch (v1.31.0: `bazelisk-linux-amd64` `37c6c243…`, `bazelisk-linux-arm64` `202bd85d…`, `bazelisk-darwin-arm64` `c3e737c6…`); repo-cache key includes the runner (`runner.os` **and** `runner.arch` — the two Linux arches need different toolchain archives), and the cache path follows the runner's Bazel output user root (`/private/var/tmp/…` on macOS. (Shipped matrix: `ubuntu-latest` + `ubuntu-24.04-arm` — macOS arm64 removed per the developer's 2026-12-20 decision, TODO above)
  - [x] `.github/workflows/ci.yml` — the Linux x86_64 `example (hello_esp32)` job stages and uploads the source-path artifacts (`app.elf`, `app.bin`, `bootloader.bin`, `partition-table.bin`) as the `hello_esp32_src` workflow artifact — kept as parity evidence for a failing check; parity.yml builds its own Bazel side (see the parity.yml row), so nothing consumes it
  - [x] `.github/workflows/parity.yml` — same-workflow-run pairing (the "simpler one that works on a PR" the Delta leaves to Implement): a `bazel` job builds `:hello_esp32_src` on Linux x86_64 and uploads the images as a same-run artifact; an `idf` job in container `espressif/idf:v6.1.1` builds the same `main/hello.c` with the same `sdkconfig.defaults` plus `CONFIG_APP_REPRODUCIBLE_BUILD=y` (and `CONFIG_IDF_TARGET="esp32"`, already in the defaults) through a minimal CMake project shell (examples/hello_esp32 is a Bazel workspace with no CMakeLists.txt), then runs `scripts/compare_parity.sh`; ready PRs, `main`, `workflow_dispatch`; the container build runs with `IDF_COMPONENT_MANAGER=0` — it fetches nothing
  - [x] `scripts/compare_parity.sh` — POSIX; per `.bin` prints both sha256 and `identical` / `differs`; when any differs, compares ELF section sizes and the global symbol set (via whichever `readelf` the environment provides, including the ESP-IDF toolchain's) and prints the report; exit 0 only when every `.bin` is identical or the fallback shows equal section sizes and symbols; a missing file exits 2 and names it
  - [x] Hermeticity job (Linux x86_64) — replaces n1's `source-build` job and extends it: builds every example with `--repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`, runs `strings` on every produced `.elf` / `.bin` and fails on a build-machine path, and runs `tests/source_build_stripped_path.sh` (n3, Review Focus 3) and `tests/source_build_rebuild_scope.sh` (n3, Review Focus 4). Deviation from this TODO as written: the scan does **not** check bare `/home/` and `/Users/` — ESP-IDF v6.1.1's prebuilt archives embed the home paths of the machines Espressif built them on (`tests/checks/no_build_paths.sh`, n3) and are linked into every prebuilt-path firmware; the scan checks the n3 build-path markers (`/execroot/`, the sandbox markers, `bazel-out`, `/tmp/bazel`, `_bazel_`) plus `/usr/include` and the checked-out tree itself
  - [x] `.github/workflows/forcebuild.yml` — add `parity.yml` to the dispatch list
  - [x] `esp_idf/private/source_build.bzl` — wipe `CMAKE_BUILD_TYPE` from the source-path CMake invocation (supervisor answer 2): rules_foreign_cc derives the build type from the exec configuration's compilation mode (opt) and CMake's Release adds `-O3 -DNDEBUG` beside the sdkconfig's `-Og`; with NDEBUG the assertions behind ESP_ERROR_CHECK and FreeRTOS's stack checks compile out and `--gc-sections` drops `esp_err.o` and `stack_check.o`, so the app image differed from idf.py's (`_esp_error_check_failed`, `esp_err_to_name`, `xPortcheckValidStackMem` missing; `.iram0.text` 0x97ff vs 0xa8d3). Root cause found by reproducing both builds locally (docker `espressif/idf:v6.1.1` reproduces the idf.py sha256 exactly); with the fix all four artifacts are byte-identical locally, ELF included
  - [x] `esp_idf/private/source_build.bzl` — hermetic objdump for ldgen's archive inspection (supervisor answer 1): the PATH shim now also symlinks the chip toolchain's own `objdump` (through the `esp_idf_toolchain_bundle` Label, e.g. `xtensa-esp32-elf-objdump`), so CMake's `CMAKE_OBJDUMP` resolves to it and never to `/usr/bin/objdump` (which reads no xtensa ELF on macOS); no host-tool fallback
  - [x] `esp_idf/qemu/build_deps.sh` — the QEMU dependencies build on macOS arm64 (supervisor answer 1): glib is configured with `-Dxattr=false` (zig's macOS libc ships `sys/attr.h` but not Apple's `sys/xattr.h`, which made glib's getxattr probe fail fatally — reproduced locally by cross-building the deps for `aarch64-macos`; QEMU uses no gio xattrs), and the zig-cc wrapper drops `-single_module` / `-Wl,-single_module` (zig's lld is the only linker here and links single-module by default; the darwin probes of libgpg-error/libgcrypt's configure pass it)
  - [x] `.github/workflows/parity.yml` — the idf.py project is named `hello_esp32_src` (the rules name their CMake project after the firmware target); the name lands in the image's app description, so a different name made `app.bin` differ by itself
  - [x] `esp_idf/qemu/build_deps.sh` — the darwin glib header shims (rounds 2–5 of the resumed proof): `arpa/nameser.h` (extracted from glib's own `__BIONIC__` definitions block in gio/gthreadedresolver.c — GETSHORT/GETLONG, HEADER, the `ns_type` enum — the exact API gio's non-bionic path was written against, plus `<stdint.h>`), `arpa/nameser_compat.h`, and `resolv.h` declaring `res_query`/`res_search`/`dn_comp`/`dn_expand` (Apple's signatures; the symbols are in zig's libSystem.tbd). Applied only when the zig target is `*macos*`/`*darwin*` so the Linux libc headers are never shadowed; glib's Carbon and Cocoa are force-disabled after meson's objc probe (the probe sees the runner's macOS SDK, zig cc's C compiles do not — gunicollate.c's CoreServices include and gio's Cocoa sources would not compile; QEMU's glib use needs neither)
  - [x] Acceptance: `parity.yml` green with the recorded sha256 — ✅ **byte-identical on all three images**, twice: runs 50594364958 and 50615075037 (`app.bin` `17d31f12…`, `bootloader.bin` `d077f8f8…`, `partition-table.bin` `7f00b6c0…` — `identical` for each, no fallback)
  - [x] Acceptance: the hermeticity job green — ✅ runs 50559432382 and 50601149549: all four steps green on Linux x86_64 (every example builds with no toolchain detection; the scan found no build-machine path in 613 outputs; RF3 and RF4 pass); one round had a pixman-download network timeout (run 50599141466) — infrastructure, green on re-run
  - [x] CI trigger defect (PR #9, extra scope from the stack): cause and fix — see "CI trigger defect" below
  - [x] macOS findings from the first `#forcebuild` run (run 50552143466, this node owns CI and its proof): (1) `MODULE.bazel` — the `idf_pip` hub resolved wheels for the **evaluating host's platform only**, because rules_python defaults `pip.parse`'s `target_platforms` to `{os}_{arch}` of the current machine; on macOS the hub had **no wheels at all** (the `macos_aarch64` specifier in `requirements_by_platform` matched no rules_python platform — the Apple platform is named `osx_aarch64`), giving `no such package '@@rules_python++pip+idf_pip//tree_sitter_c'` on every macOS job; fixed by declaring `target_platforms = ["linux_x86_64", "linux_aarch64", "osx_aarch64"]` and renaming the macOS lock's specifier to `osx_aarch64` — the hub now maps every compiled wheel to all three hosts (verified in the generated `tree_sitter_c/BUILD.bazel` locally). (2) the hermeticity and parity bazel steps passed `--repo_env` before the command word — a startup-option error; moved after `build`
  - [x] Acceptance: `tests/compare_parity_test.sh` passes (run locally, see Result)
  - [x] Acceptance: `ci.yml` green on all shipped runners (2 Linux hosts after the 2026-12-20 decision; macOS arm64 deferred — `docs/todo/2026-12-20-esp-idf-macos-arm64-qemu-source-build.md`) — ✅ run 50620479016 @ `40d5916`: 17/17 jobs green (`gate`, both `root` Linux jobs, `hermeticity`, `discover`, every `example` on both hosts)
  - [x] Acceptance: `parity.yml` green; its log records each `.bin`'s two sha256 — ✅ superseded by the item above (the gate stayed strict and the outputs were made identical; the differing-measurement history is in the row's Result and `docs/deferred-answers/2026-12-19-parity-app-bin-differs.md`)
  - [x] Acceptance: the hermeticity job green — ✅ run 50559432382: all four steps green on Linux x86_64 (every example builds with no toolchain detection; the scan found no build-machine path in 613 outputs; RF3 and RF4 pass)
- [wf 3] ⬜ `/pr-wrap #glm` Wrap — validate, clean up, verification, docs, then open the PR ready ·
  - [ ] Verification executed — result recorded
  - [ ] `docs/architecture.md` — apply the `### Architecture Update` (CI section)
  - [ ] `README.md` — supported hosts line (Linux x86_64, Linux arm64, macOS arm64); the parity claim as measured (identical, or the fallback and its reason)
  - [ ] `docs/changesets/2026-12-19-esp-idf-n10-parity-matrix.md` — write the history entry
  - [ ] (optional) `/validate-changes` risk pass — run if Implement changed files outside `## Affected Files and Docs`

## Initial Discovery

Full codebase exploration that grounded this plan:
[initial-discovery.md](./2026-12-19-esp-idf-n10-parity-matrix-initial-discovery.md).

State A below is distilled from that file. Do not duplicate grep traces or file dumps here.

### Branch state at Implement (green start)

The branch was rebased onto `origin/pr-9-esp-idf` (at `8abf36c`, the 9/10 green tip) before the
row ran — this restored the real stack order, and `origin/pr-9-esp-idf..HEAD` holds only this
PR's two `(10/10)` commits. The ancestor-functionality gate (0b) passes: the changeset's
Inherited Dependencies table names n1–n9 green, and on the rebased tree `ci.yml`,
`forcebuild.yml`, the 3-host locks, the source-path scripts and every example workspace are
implemented, not stubs.

### CI trigger defect (PR #9 — extra scope of this node, which owns CI)

**Symptom.** On PR #9 at 2026-12-19T21:18:49Z a `ready_for_review` event produced no working CI
run: the run created 6 s later (run 50540994445, head `2514624`) completed with **every build job
skipped** — `root`, `source-build`, `discover`, `example` — exactly as on a draft. The team fell
back to `workflow_dispatch` runs.

**Cause.** The job-level gate `if: github.event_name != 'pull_request' ||
github.event.pull_request.draft == false` decided from the event payload's `draft` field, which
is a **snapshot**: when a push and `gh pr ready` arrive together (as the Wrap steps send them),
the run created at the ready transition can still carry `draft: true`, so every job's `if`
evaluated false, and no other event ever delivered a full run. b99d1ee's concurrency fix (the
draft state in the group) stopped the draft-snapshot run from *cancelling* the ready run, but the
ready run itself could still *skip* on the same stale snapshot — the race moved from "cancelled"
to "skipped".

**Fix.** The draft decision moved out of the payload and into a `gate` job that always runs and
reads the PR's **current** state from the API (`gh api repos/$REPO/pulls/$PR --jq '…draft'`,
treating the `ready_for_review` action itself as run-always). Every build job (`root`,
`hermeticity`, `discover`, `example`) now gates on `needs.gate.outputs.build == 'true'`, so a run
decides correctly no matter which event carried it. The b99d1ee draft-state split of the
concurrency group is removed: with runtime gating every surviving run of a head is a full run,
so one group per PR again guarantees exactly one run per head (and never two parallel runs of
the same commit). `parity.yml` gets the same gate.

## Prerequisites

### Deferred TODOs

*(Scanned `docs/todo/`: empty at planning. n2 may add a TODO for the `bazel_cc_hermetic` repin
if H1 is still open when n2 wraps; the Implement row checks `docs/todo/` again on its rebased base.)*

| Item | Verdict | Disposition | Outcome |
|---|---|---|---|
| `docs/todo/2026-12-20-esp-idf-macos-arm64-qemu-source-build.md` | ⛔ Blocking | Deferred here by the developer's 2026-12-20 decision (Linux now, macOS follow-up) | ⏸ **Deferred** — the macOS arm64 leg moved out of this PR's matrix with the shim work (`131d1a7..fae72db`) kept on the branch; the open blocker is glib's mount-table probes under zig's darwin libc (`gunixmounts.c`). The follow-up PR continues from the TODO without a round cap |

### Code Issues

*(Scanned `docs/code-issues/`: empty.)*

## Affected Files and Docs

- **CI**: `.github/workflows/ci.yml` (matrix, artifact upload, hermeticity job),
  `.github/workflows/parity.yml` (new), `.github/workflows/forcebuild.yml` (dispatch list)
- **Scripts**: `scripts/compare_parity.sh` (new)
- **Tests**: `tests/compare_parity_test.sh` (new, with fixtures under `tests/testdata/parity/`)
- **Docs** (at wrap): `docs/architecture.md`, `README.md`, `docs/changesets/2026-12-19-esp-idf-n10-parity-matrix.md`

## Related Feature Documentation

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md) §9 (G11, G12)
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md) node E10
- No PRD: Infra, no user-visible behaviour delta.

## Summary

Run CI on the two Linux hosts this PR ships (macOS arm64 is a follow-up — `docs/todo/2026-12-20-esp-idf-macos-arm64-qemu-source-build.md`), add a job that builds the same project with `idf.py` in
Espressif's v6.1.1 container and compares its outputs with the Bazel outputs, and add a job that
proves the builds embed no host path and do not need host tools. No build output changes.

## Background

The design promises three host platforms (G11) and PR checks that prove real ESP-IDF (G12): QEMU
boot, source build, build-only chips, `idf.py` parity and hermeticity (§9). Until this node, CI is
Linux x86_64 only (n1), and nothing compares the Bazel source path with `idf.py`. This node
measures; it does not change what any rule produces.

## Scope

- **CI**: Linux 2-host matrix for the root and every example (macOS arm64 deferred — the TODO above); parity workflow; hermeticity job
- **Scripts**: `scripts/compare_parity.sh` with its test
- **Testing**: `tests/compare_parity_test.sh`; every CI job green
- **Docs**: `docs/architecture.md` CI section, `README.md` hosts line

## Technical Changes

### State A (Current — what the predecessors deliver by this node's Implement row)

- n1: `ci.yml` with `root`, `discover`, `example` jobs on `ubuntu-latest` only; `forcebuild.yml`
  dispatching `ci.yml`.
- n2–n9: every example workspace (`hello_esp32`, `hello_esp32c3`, `toolchains`, `components`,
  `zigbee_ed_esp32c6`, `zigbee_zc_esp32h2`, …), locks for all 3 hosts (n2), QEMU built from source
  on Linux x86_64 and macOS arm64 (n4 spike), `CONFIG_APP_REPRODUCIBLE_BUILD=y` forced (n3), and
  the RF3/RF4 scripts `tests/source_build_stripped_path.sh`, `tests/source_build_rebuild_scope.sh` (n3).
- No parity workflow, no `compare_parity.sh`, no arm64 or macOS runner.

### State B (Target)

- `ci.yml` runs `root (build + test)` and `example (<name>)` on `ubuntu-latest`,
  `ubuntu-24.04-arm` and `macos-latest`. (As shipped, the matrix is `ubuntu-latest`,
  `ubuntu-24.04-arm` — macOS arm64 moved to the follow-up TODO.)
- `parity.yml` builds `examples/hello_esp32` with `idf.py` in `espressif/idf:v6.1.1` and runs
  `scripts/compare_parity.sh` against the Bazel artifacts from the Linux x86_64 job. Goal:
  byte-identical `partition-table.bin`, `bootloader.bin` and app `.bin`. If not identical, the
  script compares ELF section sizes and the global symbol set, and the changeset records the reason.
- A hermeticity job on Linux x86_64: no host path in any output; the PATH-stripped build (RF3) and
  the rebuild-scope check (RF4) pass.
- `forcebuild.yml` dispatches `ci.yml` and `parity.yml`.

### Delta (What's Changing)

#### `.github/workflows/ci.yml`
- `strategy.matrix.os` on `root` and `example`; artifact upload; new `hermeticity` job.

#### `.github/workflows/parity.yml` (new)
- Container job, `needs` the uploaded artifact (same workflow run, or downloads it from the CI run
  of the same SHA — the Implement row picks the simpler one that works on a PR).

#### `scripts/compare_parity.sh`, `tests/compare_parity_test.sh` (new)
- The comparison and its fixture test.

#### `.github/workflows/forcebuild.yml`
- `for wf in ci.yml parity.yml; do`.

### Architecture Update

- **Doc:** `docs/architecture.md` — section "CI"
- **Update:** CI runs the root and each example on Linux x86_64 and Linux arm64 (macOS arm64 follows in the TODO above); a
  parity job compares the source path with `idf.py` in `espressif/idf:v6.1.1`; a hermeticity job
  checks outputs for host paths and builds with a stripped `PATH`.

## Verification

**Method:** V3 — deterministic commands whose before- and after-output are recorded here; plus V1
for the new comparison script (`tests/compare_parity_test.sh`, fail→pass).
**Command:**
1. `grep -n 'runs-on\|matrix\|container' .github/workflows/*.yml` — the hosts and containers CI uses.
2. `gh pr checks <this PR>` after a `#forcebuild` comment — every `ci.yml` job on the shipped runners, `parity.yml`, the hermeticity job.
3. The `parity.yml` log: for each of `partition-table.bin`, `bootloader.bin`, the app `.bin`, both sha256 and `identical` / `differs`; when any differs, the section-size and global-symbol report and the recorded reason.
4. `sh tests/compare_parity_test.sh`.
**Before:** recorded 2026-12-19 at commit 2, then **re-recorded on the rebased base** (n1–n9
green) at green start, 2026-12-19.

1. `grep -n 'runs-on\|matrix\|container' .github/workflows/*.yml` — on the rebased base n1's
   `ci.yml` and n1's `forcebuild.yml` exist, every job on `ubuntu-latest` only, the only matrix
   is the per-example one, and no job uses a container:

   ```
   .github/workflows/ci.yml:27:    runs-on: ubuntu-latest            # root
   .github/workflows/ci.yml:69:    runs-on: ubuntu-latest            # source-build
   .github/workflows/ci.yml:101:    runs-on: ubuntu-latest           # discover
   .github/workflows/ci.yml:117:    name: example (${{ matrix.example }})
   .github/workflows/ci.yml:119:    runs-on: ubuntu-latest           # example
   .github/workflows/ci.yml:122:      matrix:                        # by example, not by OS
   .github/workflows/docs-wip-wrap-check.yml:21:    runs-on: ubuntu-latest
   .github/workflows/forcebuild.yml:30:    runs-on: ubuntu-latest
   ```

   (OS and container lines absent — one runner, no OS matrix, no container.)

2. `ls .github/workflows/` → `ci.yml docs-wip-wrap-check.yml forcebuild.yml`. **No `parity.yml`,
   no parity job.**
3. No parity log (no job).
4. `sh tests/compare_parity_test.sh` → exit 1: `FAIL: scripts/compare_parity.sh does not exist`
   (re-run after the rebase — same failure, for the same reason).
   The test fixes the comparator's contract on `tests/testdata/parity/`: identical outputs → exit 0
   and `<file> … identical` per `.bin`; a differing `app.bin` → `app.bin … differs`, the fallback
   runs and names the missing `app.elf`, non-zero exit; a missing file → exit 2.
**After:** measured 2026-12-19/20 on this branch, commits `0f303b9`…`42bce33`:
1. command 1 lists the 2 shipped runners (`ubuntu-latest`, `ubuntu-24.04-arm`) on `root` and
   `example`, and the `espressif/idf:v6.1.1` container in `parity.yml` — ✅
2. command 2 — ✅ all dispatched jobs green on the shipped runners (CI run 50620479016:
   17/17 on `40d5916`; the macOS arm64 leg moved to the follow-up TODO)
3. command 3 — the parity log records `bootloader.bin` and `partition-table.bin` identical and
   `app.bin` differs with the section-size and global-symbol report; the reason and gate decision
   are the deferred answer `docs/deferred-answers/2026-12-19-parity-app-bin-differs.md` — ⛔
4. command 4 passes — ✅

**Why this is the right rung.** Nothing in a build output changes, so there is no behaviour to
test with a fail→pass test; the CI configuration can only be proven by running it (V3). The one
new piece of logic, `compare_parity.sh`, gets a V1 fixture test.

## Testing Plan

### Testing Strategy

**The PR's tests**: `sh tests/compare_parity_test.sh` locally. Everything else is CI: the PR's
checks on all shipped runners after `#forcebuild`.

**Primary test approach:** run the workflows; a fixture test for the comparison script.

### Testing Options Analysis

#### Option 1: CI runs plus a fixture test for the script (chosen)
**Test level**: CI jobs + a shell test
**Scope**: matrix coverage, parity result, hermeticity; the script on identical and on differing
fixture files.
**Assertions**:
- identical fixtures → exit 0, output lists each file as `identical` with one sha256
- differing `.bin` fixtures with equal ELF section sizes and symbols → fallback report, exit 0, reason line
- differing section sizes → exit 1, the differing section named

#### Option 2: A Bazel test that runs `idf.py`
**Trade-offs**: `idf.py` needs the Espressif container and host Python; a Bazel test may not use
either. Rejected.

### Testing Principles Applied

- The parity side outside Bazel is the reference (`idf.py`), not the system under test, so it may
  use the container's own tools.
- The Bazel side runs with `--repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`, as everywhere.

## Acceptance Tests

- **Script test**: `tests/compare_parity_test.sh` — identical, differing-but-equal-structure and
  differing-structure fixtures
- **CI**: `ci.yml` `root (build + test)` and every `example (<name>)` on `ubuntu-latest`,
  `ubuntu-24.04-arm` (macOS arm64 — the follow-up TODO)
- **CI**: `parity.yml` green with the recorded sha256 lines
- **CI**: the hermeticity job green

## Technical Debt & Production Readiness

- arm64 and macOS runners cost more minutes; drafts still skip build checks (`#forcebuild` only).
- **macOS arm64 is deferred**: glib under zig's darwin libc needs a chain of header/probe
  shims — the work and the open blocker (`gunixmounts.c`) live in
  `docs/todo/2026-12-20-esp-idf-macos-arm64-qemu-source-build.md`.
- Parity covers `hello_esp32` only; other source-path examples are not compared.

## Decisions & Trade-offs

- **Red step (pass 2), decided without review:** the before-state is recorded on this branch, not
  on a green n1–n9 (they are red now); the Implement row re-records command 1. The gap test is
  plain `sh` run by CI, not a Bazel target, because it tests a CI script; its fixtures carry no ELF,
  so the "differs" case proves that the fallback starts and names what it needs.
- **Byte-identical is the goal, the fallback is documented, not silent.** If paths or the
  container environment make identical bytes impossible, the reason is written here at Implement
  time with the measured difference.
- **Parity on Linux x86_64 only**: the Espressif container is an x86_64/arm64 Linux image; one
  host is enough to compare the build, and the other hosts are covered by the matrix.
- **The hermeticity job reuses n3's RF3/RF4 scripts** rather than writing new ones.

## Inherited Dependencies — do not implement here

| Symbol / module | Owned by | State during this PR's implement | What this PR does |
|---|---|---|---|
| `ci.yml`, `forcebuild.yml`, `tests/run_examples.sh` | n1 | green | extends the workflows |
| host toolchains and the 3 locks | n2 | green | runs them on the 3 runners |
| source path, `CONFIG_APP_REPRODUCIBLE_BUILD=y`, `tests/source_build_stripped_path.sh`, `tests/source_build_rebuild_scope.sh` | n3 | green | calls them from CI |
| QEMU from source on 3 hosts | n4 | green | runs the boot tests on every runner |
| every example workspace | n3–n9 | green | runs them on every runner |

**Greenable independently?** no — needs n1…n9 green first (the matrix runs every example; parity
needs n3's source path).

## Stack Context

**Stack**: bazel_esp_idf · slug **`#esp-idf`** — this PR is **10 of 10** · [#11](https://github.com/mantasindrasius/bazel-esp-idf/pull/11)
**Branch**: `pr-10-esp-idf` · **Base**: `pr-9-esp-idf`
**Successor**: none — top of stack. This PR's own GitHub URL is recorded here after submit.
**Kind**: infra · behaviour-preserves — the `Type` from the header
**Workflow**: preset `infra` · planned by `/plan-ft-dev` · pass-2 = the V3 before-output + the compare_parity gap test — the rows themselves are this changeset's `## Workflow`

Why the boundary falls here: everything that measures the finished rules across hosts and against
`idf.py`, and nothing that changes what any build produces.

### Owned API surface

- `.github/workflows/parity.yml`, the matrix and hermeticity job in `ci.yml`, the dispatch list in `forcebuild.yml`
- `scripts/compare_parity.sh`, `tests/compare_parity_test.sh`

### Green wave

**Wave:** 8 of 8
**Node:** n10
**Concurrent with:** none — this node is alone in its wave
**Blocks:** nothing

Real dependency edges, as opposed to the branch line:

    n1 → n2    n2 → n3, n6    n3 → n4, n5, n6    n4 → n6, n7    n6 → n7, n8    n8 → n9    n1…n9 → n10

### Greenable independently?

**no — blocked by n1…n9** (`pr-1-esp-idf` … `pr-9-esp-idf`): the matrix runs every example and
parity compares n3's source-path output. A job still red for that reason is blocked-on-n<j>, not a
failure.

### Trunk-merge safety

**When this PR merges alone:** the root build and every example keep working
(`bazel build //...`, `tests/run_examples.sh <example>` for each); only CI configuration and one
script change. A runner that cannot build an example is a finding to fix in this PR before it
merges, never a reason to drop the runner silently.

## Deferred Answers

- `docs/deferred-answers/2026-12-19-parity-app-bin-differs.md` — the idf.py app image keeps
  error-check/stack-check code the Bazel source path drops; parity stays red until the delta is
  fixed by the node that owns the source path (recommended), or the developer picks one of the
  recorded alternatives.

## References

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md)
