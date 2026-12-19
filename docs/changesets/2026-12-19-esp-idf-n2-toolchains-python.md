# Chip gcc and zig host toolchains and the hermetic IDF Python, declared by the module

**Date:** 2026-12-19
**Type:** Feature
**Files:** `MODULE.bazel`, `MODULE.bazel.lock`, `esp_idf/BUILD.bazel`, `esp_idf/chips.bzl`,
`esp_idf/chips_test.bzl`, `esp_idf/platforms/BUILD.bazel`, `esp_idf/private/*`,
`esp_idf/python/*`, `examples/toolchains/`, `.github/workflows/ci.yml`, `README.md`,
`docs/architecture.md`, `docs/features/toolchains.md`

Implemented PR #2 of the `#esp-idf` stack (planned by
`/plan-red`, greened by `/green #glm`). The module declares, through `bazel_cc_hermetic`'s `cc`
extension as a non-root-capable module (H1 in `bazel_cc_hermetic`, pinned at main's merge commit
`b7d08c050f69ff80b3ee66dc7b5e1ef5fdaa93e2`): the xtensa and riscv32 gcc archives
(`esp-15.2.0_20251204`, sha256-pinned, 3 hosts), one `cc.compiler` per architecture with
`env = {"GCC_EXEC_PREFIX": "{archive_root}/lib/gcc/"}` (the gcc 15 dynconfig fix), one
freestanding `cc.target` per chip, the zig 0.17.1 host toolchains, and library-module
registration. The consumer surface: `bazel_dep(bazel_esp_idf)` plus the repeated
`git_override(bazel_cc_hermetic)` — no `cc` tags. Green-stage probes decided the current
behaviour: `rules_foreign_cc` `tools` tags from a non-root module never register a toolchain
(and `tools.explicit()` is root-only), so a consumer repeats the tags and its root's tags
suppress the defaults; the example registers the cc hub from its root so the hub toolchains
precede `rules_cc`'s autoconf fallback. Python 3.12 (`rules_python` 2.5.0) with the IDF v6.1.1
requirements behind one hashed lock per host (`requirements_lock_{linux_x86_64,linux_aarch64,
macos_aarch64}.txt`, binary wheels only, `esptool` the one sdist; regenerate with
`esp_idf/python/update_locks.sh`, `--check` as a CI step), the `idf_pip` pip hub, and the
`//esp_idf/private:idf_python` launcher (`-m`, `-c`, script forms; `-u -B -E -s` skipped).
`esp_idf/chips.bzl` `CHIPS` and the four `//esp_idf/platforms:<chip>` platforms. New consumer
example `examples/toolchains`: no `cc` tags, four `platform_binary` ELF-machine tests (e_machine
94 / 243), green in its two modes; `examples/esp_idf_legacy` unchanged and still green.

**Verification:** `bazel test //esp_idf/...` (3 tests) and `tests/run_examples.sh toolchains`
(4 tests × 2 modes) green, on top of the red step's 7 recorded failures — V1 fail→pass.
`tests/run_examples.sh esp_idf_legacy` still green (trunk-merge safety). `buildifier` clean on
the changed Starlark files.

Builds on the open deferred answer
`docs/deferred-answers/2026-11-28-esp-gcc15-dynconfig-gcc-exec-prefix.md` (its
`GCC_EXEC_PREFIX` pick, recorded as the record's `**Progress:**`; the record stays open for
review). No new deferred answers were recorded by this change.
