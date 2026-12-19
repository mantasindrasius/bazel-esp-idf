# Bootstrap bazel_esp_idf — root module, the moved example on `git_override`, CI

**Date:** 2026-12-19
**Type:** Infra
**Files:** `MODULE.bazel`, `.bazelversion`, `.bazelrc`, `.bazelignore`, `tests/run_examples.sh`,
`tests/BUILD.bazel`, `examples/esp_idf_legacy/MODULE.bazel`, `.github/workflows/ci.yml`,
`.github/workflows/forcebuild.yml`, `docs/architecture.md`, `README.md`

Made `bazel-esp-idf` a Bazel module. The root `MODULE.bazel` (`bazel_esp_idf` 0.0.0) carries the
no-host-toolchain `.bazelrc` (`--repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`), Bazel 9.3.3 and a
real `sh_test` over the shared example runner, so `bazel build //...` and `bazel test //...` both
succeed in the root. `examples/esp_idf_legacy` — the ESP-IDF 5.5 example that moved here from
`bazel_cc_hermetic` with its history — resolves `bazel_cc_hermetic` through a pinned `git_override`
(`c924475afcb979da43e3e6b8d22b34b04a2882f9`) instead of the old `local_path_override`, and passes
the same 3 tests it passed there (`app_elf_machine_test`, `app_symbols_test`, `app_entry_test`,
green in `test //...` and `test -c opt //...`). Linux CI (`ci.yml`) runs the root and one job per
example discovered from `examples/*/MODULE.bazel`; `forcebuild.yml` starts the checks on a draft PR
via a `#forcebuild` comment.

**Deferred answers** — decided under `#yolo`, awaiting review at wrap:
- `docs/deferred-answers/2026-12-19-esp-idf-root-skeleton-before-n1-green.md` — Technical: who creates the root module the stack's red steps compile against, before n1 is green? → a) n1's commit 2 carries the root skeleton (asker)
- `docs/deferred-answers/2026-12-19-forcebuild-yml-cannot-fire-before-main.md` — Technical: how is the `ci.yml`-green acceptance proven when `forcebuild.yml` cannot fire until it lands on `main`? → a) manual `workflow_dispatch` on the head branch — the same event forcebuild.yml sends (asker)
