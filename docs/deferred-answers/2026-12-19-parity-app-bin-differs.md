# 2026-12-19 — parity: the idf.py app image keeps code the Bazel source path drops

**Kind:** Technical
**Source:** `docs/1-WIP/2026-12-19-esp-idf-n10-parity-matrix.md` (PR #11, stack `#esp-idf` node 10/10)
**Asked by:** `/green` `[wf 2]` Implement (n10)
**Touches:** `.github/workflows/parity.yml`, `scripts/compare_parity.sh`, the source-path rules of n3 (`esp_idf/private/`)
**Status:** Answered by the developer (relayed by the supervisor, 2026-12-20)
**Decision:** 2. Parity → "Fix rules in #11" — the parity gate stays strict; find and fix the config/define/flag difference in the source-path rules so the outputs match. Do not loosen `compare_parity.sh`.

## Question

The parity job (PR #11's `parity.yml`, run 50556006634) built `examples/hello_esp32`'s source path
twice — Bazel and `idf.py` in `espressif/idf:v6.1.1`, same `sdkconfig.defaults` plus
`CONFIG_APP_REPRODUCIBLE_BUILD=y` — and measured:

- `bootloader.bin` — **identical** (`d077f8f8…`)
- `partition-table.bin` — **identical** (`7f00b6c0…`)
- `app.bin` — **differs** (`bd1c8845…` vs `7f161dd0…`); the fallback compared the ELFs and found
  the idf.py build's `.iram0.text` larger (`00a8d3` vs `0097ff`) with three extra global symbols:
  `_esp_error_check_failed`, `esp_err_to_name`, `xPortcheckValidStackMem` — error-check and
  stack-check code that the stock idf.py build keeps and the Bazel source-path build drops.

The comparator's contract (and the changeset's) exits 1 on a structural difference, so
`parity.yml` cannot go green while the difference exists. Making the outputs match means changing
what the source-path rules produce — which this node must not do ("this node measures; it does not
change what any rule produces"). The changeset's acceptance says both "parity.yml green" and "the
fallback report with the reason if any differs"; with a structural difference those two contradict
each other. Which way does parity go?

## Options as asked

| | Option | Consequence |
|---|---|---|
| a) **(recommended)** | Parity stays red as the finding it is; a successor owning the source path (n3's rules) finds why the Bazel build drops the error-check/stack-check code and aligns it, and parity goes green by the existing contract | Honest gate; this PR ships the measurement, the recorded report and the open red check. CI on this PR stays red until that successor lands |
| b) | The parity job tolerates the comparator's exit 1 by pinning the accepted difference (the exact symbols and sections) and failing only on a NEW difference | Green CI today, but normalizes a real output difference and adds a pinning mechanism nobody planned |
| c) | Drop the parity job from this PR | Loses the G12 promise the design makes; rejected by the changeset |

**Asker's pick:** a) — the difference is exactly what the parity job exists to expose; weakening
the check to ship green today would bury it.

## Supervisor review

**Reviewed by:** the developer, relayed by the supervisor, 2026-12-20
**Verdict:** Answered

The developer's answer, verbatim:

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

**Supervisor's pick:** 2 — fix the rules in #11; the parity gate stays strict.

## What was built on it

- `scripts/compare_parity.sh` — unchanged by this decision; exits 1 on a structural difference
  (tested by `tests/compare_parity_test.sh`, green).
- `.github/workflows/parity.yml` — the gate stayed strict and the outputs were made identical
  instead: `parity.yml` is green with all three images `identical` (`app.bin` `17d31f12…`,
  `bootloader.bin` `d077f8f8…`, `partition-table.bin` `7f00b6c0…` — runs 50594364958 and
  50615075037). The fix that made it identical: wiping `CMAKE_BUILD_TYPE` from the source-path
  CMake invocation (`esp_idf/private/source_build.bzl`) and naming the idf.py project after the
  firmware target.
- The changeset's `[wf 2]` row records the full history; the macOS arm64 leg of the matrix is
  still red on a separate chain (glib under zig's darwin libc) and is the row's ⛔.

## To override

- b): add a pinning step to `.github/workflows/parity.yml`'s compare step (capture the
  comparator's exit, compare the fallback report against a pinned list) — small, contained in the
  one workflow.
- c): remove `parity.yml` and the `forcebuild.yml` dispatch entry — small, but reopens the design's
  G12 (real-ESP-IDF PR checks).
- a) itself: the fixing work belongs to the source-path owner (n3's rules,
  `esp_idf/private/`), not to this node.
