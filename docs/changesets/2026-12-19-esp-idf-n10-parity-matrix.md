# idf.py parity gate, two-host Linux CI matrix and hermeticity checks

**Date:** 2026-12-19 (wrapped 2026-12-20)
**Type:** Infra (with two bug-level fixes to merged predecessor code, by the developer's consent)
**Files:** `.github/workflows/ci.yml`, `.github/workflows/parity.yml`, `.github/workflows/forcebuild.yml`, `MODULE.bazel`, `esp_idf/private/source_build.bzl`, `esp_idf/qemu/build_deps.sh`, `scripts/compare_parity.sh`, `tests/compare_parity_test.sh`, `tests/testdata/parity/`

PR #11 of the `#esp-idf` stack (node n10, 10/10 — the last node).

CI now runs the root module and every example on **Linux x86_64 and Linux arm64**
(`ubuntu-latest`, `ubuntu-24.04-arm`); macOS arm64 moved to a follow-up PR by the developer's
2026-12-20 decision — the glib-under-zig shim work stays on the branch (darwin-gated, inert on
Linux) and continues there without a round cap (`docs/todo/2026-12-20-esp-idf-macos-arm64-qemu-source-build.md`).

- **Parity workflow** (`.github/workflows/parity.yml`): one job builds `examples/hello_esp32`'s
  `:hello_esp32_src` with Bazel, another builds the same `main/hello.c` with the same
  `sdkconfig.defaults` (plus the forced `CONFIG_APP_REPRODUCIBLE_BUILD=y`) through a minimal CMake
  project named after the firmware target with `idf.py` in `espressif/idf:v6.1.1`
  (`IDF_COMPONENT_MANAGER=0` — the minimal project fetches nothing), then
  `scripts/compare_parity.sh` compares the images. The gate stays strict and the outputs are
  **byte-identical**: `app.bin` `17d31f12…`, `bootloader.bin` `d077f8f8…`,
  `partition-table.bin` `7f00b6c0…`, recorded in the job log (runs 50594364958, 50615075037).
- **Hermeticity job** (`ci.yml`): every example builds with
  `--repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`; `strings` runs over every produced
  `.elf`/`.bin` and fails on a build-machine path (the n3 build-path markers plus `/usr/include`
  and the checked-out tree; bare `/home/` and `/Users/` are excluded because ESP-IDF's prebuilt
  archives embed the build machines' own home paths); the stripped-`PATH` build (n3 RF3) and the
  rebuild-scope check (n3 RF4) pass.
- **CI trigger fix (bug fix, PR #9's code)**: a `ready_for_review` event could produce a run with
  every build job skipped — the payload's `draft` field is a snapshot, and the run created at the
  ready transition could still carry `draft: true` (PR #9, run 50540994445). The draft decision
  moved into a `gate` job that always runs and reads the PR's **current** state from the API; every
  build job gates on `needs.gate.outputs.build`, in `ci.yml` and `parity.yml` alike, and the
  draft-state split of the concurrency group is gone.
- **Parity fix (bug fix, n3's source-path rules)**: the source-path CMake call no longer passes
  `CMAKE_BUILD_TYPE` (`esp_idf/private/source_build.bzl` wipes it) — rules_foreign_cc derived
  Release from the exec configuration, and NDEBUG compiled out the assertions behind
  `ESP_ERROR_CHECK` and FreeRTOS's stack checks, dropping `esp_err.o` and `stack_check.o` from the
  image (`.iram0.text` 0x97ff vs idf.py's 0xa8d3; `_esp_error_check_failed`, `esp_err_to_name`,
  `xPortcheckValidStackMem` missing). With the wipe — plus naming the idf.py project after the
  firmware target — all four artifacts are byte-identical with idf.py's, ELF included (reproduced
  locally against docker `espressif/idf:v6.1.1`).
- **Hermetic objdump**: the source path's PATH shim also symlinks the chip toolchain's own
  `objdump` (through the `esp_idf_toolchain_bundle` Label), so ldgen's archive inspection
  (`CMAKE_OBJDUMP`) never resolves to `/usr/bin/objdump` — which reads no xtensa ELF on macOS. No
  host-tool fallback.
- **Wheel hub for all three hosts**: `MODULE.bazel` pins `pip.parse`'s `target_platforms` to
  `linux_x86_64`, `linux_aarch64`, `osx_aarch64` (and renames the macOS lock's specifier
  accordingly) — before this, the hub resolved wheels for the evaluating host's platform only, so
  every non-Linux-x86_64 job failed on missing wheels.
- `forcebuild.yml` dispatches `ci.yml` and `parity.yml`.

Verification (V3 + V1, `bazel --nohome_rc`): the recorded before/after of the workflows' runners
and containers; 17/17 dispatched CI jobs green on `40d5916` (run 50620479016: `gate`, both Linux
`root` jobs, `hermeticity` all four steps, `discover`, every `example` on both hosts) and
`parity.yml` green with all three images `identical` (run 50620459257);
`tests/compare_parity_test.sh` (identical, differs-with-fallback, missing-file cases);
`buildifier` on the changed files clean; `bazel build //...`, `bazel test //esp_idf/...` (13/13),
`tests/run_examples.sh hello_esp32` (11/11) at wrap.

**Deferred answers** — decided under `#yolo`, awaiting review at wrap:
- `docs/deferred-answers/2026-12-19-parity-app-bin-differs.md` — the first parity run measured
  `app.bin` structurally differing (the idf.py build kept error-check/stack-check code the Bazel
  source path dropped) → the gate stayed strict and the rules were fixed until byte-identical
  (developer, relayed 2026-12-20: "Fix rules in #11"; asker: `/green` row `[wf 2]`).
