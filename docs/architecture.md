# Architecture

How `bazel_esp_idf` is put together: what lives in the root module, how the example workspaces
relate to it, and what CI runs.

## Repository layout

```
MODULE.bazel              the root module (bazel_esp_idf 0.0.0): the ESP-IDF rules land here
.bazelversion             Bazel 9.3.3 (Bazelisk reads it)
.bazelrc                  common --repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1 — no host toolchain
.bazelignore              examples/ and .worktrees/ are separate workspaces, invisible to the root
esp_idf/                  the ESP-IDF rules (added by later PRs of the #esp-idf stack)
tests/
  run_examples.sh         the shared example runner
examples/<name>/          one Bazel workspace per example, each with its own MODULE.bazel
.github/workflows/        ci.yml, forcebuild.yml
docs/                     features/, architecture.md, changelog/, changesets/, 1-WIP/, …
```

### The root module

The root module holds the rules this repository offers. Every later node of the `#esp-idf` stack
compiles against it. Its own build is proven by `bazel build //...` and `bazel test //...` — the
root carries a real test (`tests/BUILD.bazel`), because a module with no targets fails both
commands rather than succeeding trivially.

`.bazelrc` sets `--repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1` so no build action ever sees the
host compiler, headers or libc: compilers come from `bazel_cc_hermetic`, Python from
`rules_python`, cmake and ninja from pinned `rules_foreign_cc` binaries.

### Example workspaces

Each `examples/<name>/` is its own Bazel workspace, ignored by the root through `.bazelignore`.
An example resolves `bazel_cc_hermetic` with its **own** `git_override`, pinned to a commit —
an override only takes effect in the root module of a workspace, so an example cannot inherit one
from this repository's root. Example workspaces set the same no-host-toolchain `--repo_env` in
their own `.bazelrc` files.

`tests/run_examples.sh` runs one or more example workspaces. Each example lists its Bazel
invocations (one per line) in `run_examples.modes`; without that file the default modes are
`test //...`, `test -c opt //...` and `build --force_pic //...`.

### CI

`.github/workflows/ci.yml` runs on Linux x86_64 for `main`, ready-for-review PRs and manual
dispatch:

- `root (build + test)` — `bazel build //...` and `bazel test //...` in the root module;
- `discover examples` — one entry per `examples/*/MODULE.bazel`, so a new example workspace
  becomes its own check with no workflow edit;
- `example (<name>)` — `tests/run_examples.sh <name>` for each discovered example, in all of its
  modes.

Bazelisk is installed from a sha256-pinned release. Draft PRs run no build checks;
`.github/workflows/forcebuild.yml` starts them on a `#forcebuild` PR comment.
