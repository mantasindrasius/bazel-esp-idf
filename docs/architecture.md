# Architecture

How `bazel_esp_idf` is put together: what lives in the root module, how the example workspaces
relate to it, and what CI runs.

## Repository layout

```
MODULE.bazel              the root module (bazel_esp_idf 0.0.0): the ESP-IDF rules land here
.bazelversion             Bazel 9.3.3 (Bazelisk reads it)
.bazelrc                  common --repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1 — no host toolchain
.bazelignore              examples/ and .worktrees/ are separate workspaces, invisible to the root
esp_idf/
  chips.bzl               the CHIPS table — the one table of per-chip data
  platforms/BUILD.bazel   one platform per chip (cpu constraint + @platforms//os:none)
  private/idf_python.py   the hermetic IDF Python launcher (py_binary //esp_idf/private:idf_python)
  python/                 the IDF requirements, one hashed lock per host, update_locks.sh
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

## Toolchains and Python

The module declares its toolchains through `bazel_cc_hermetic`'s `cc` extension, in its own
`MODULE.bazel`, as a non-root-capable module: the chip gcc compilers (xtensa and riscv32,
`esp-15.2.0_20251204` — the ESP-IDF v6.1.1 toolchain, every archive pinned with `sha256`), one
`cc.target` per chip (esp32, esp32c3, esp32c6, esp32h2 — all freestanding), and the zig 0.17.1
host toolchains. The gcc 15 dynconfig compilers get
`env = {"GCC_EXEC_PREFIX": "{archive_root}/lib/gcc/"}` so they resolve their builtin headers
inside the archive instead of an absolute install prefix. In a consumer's module graph the hub
scopes the targets to `bazel_esp_idf__<target>`; inside the module the unscoped names resolve.

`register_toolchains("@cc_toolchains//:all")` in the module registers its toolchains for
consumers that register nothing — a consumer still writes no `cc` tags. The three riscv32 chips
share one compiler; `//esp_idf/platforms:<chip>` is one platform per chip (cpu constraint +
`@platforms//os:none`), and the chip among the three is chosen by IDF (`IDF_TARGET`) or the
prebuilt libs, not by the compiler. `esp_idf/chips.bzl` holds `CHIPS`, the one table of per-chip
data (arch, gcc, tool prefix, cpu constraint, QEMU machine, libs package, bootloader offset).

Python comes from `rules_python` 2.5.0: a 3.12 toolchain and a `pip.parse` hub `idf_pip` built
from one fully hashed lock per host platform (the packages of IDF v6.1.1's
`requirements.core.txt` resolved against IDF's `espidf.constraints.v6.1.txt`; regenerated with
`esp_idf/python/update_locks.sh`, whose `--check` runs as a CI step). Every IDF Python tool runs
through `//esp_idf/private:idf_python`, a launcher over the hermetic interpreter.

The `tools` tags of `rules_foreign_cc` 0.17.0 (cmake 4.0.7 binary, ninja 1.12.1 binary,
make/m4/pkgconfig noop) are declared here for this module's own builds, but a non-root tag never
registers a toolchain and `tools.explicit()` is root-only — so a consumer that wants the pinned
cmake and ninja repeats the tags in its own root `MODULE.bazel`, where its tags suppress the
matching defaults (`examples/toolchains` does exactly that). For host/exec builds a consumer
also registers the hub from its root (`use_repo(cc, "cc_toolchains")` +
`register_toolchains("@cc_toolchains//:all")`) so those registrations precede `rules_cc`'s
autoconf fallback; the consumer-facing contract is in
[`docs/features/toolchains.md`](features/toolchains.md).

### Example workspaces

Each `examples/<name>/` is its own Bazel workspace, ignored by the root through `.bazelignore`.
An example resolves `bazel_cc_hermetic` with its **own** `git_override`, pinned to a commit —
an override only takes effect in the root module of a workspace, so an example cannot inherit one
from this repository's root. Example workspaces set the same no-host-toolchain `--repo_env` in
their own `.bazelrc` files.

`tests/run_examples.sh` runs one or more example workspaces. Each example lists its Bazel
invocations (one per line) in `run_examples.modes`; without that file the default modes are
`test //...`, `test -c opt //...` and `build --force_pic //...`.

`examples/toolchains` is the consumer example: it declares `bazel_dep(bazel_esp_idf)` and no
`cc` tags of its own — the chip toolchains it builds its four `platform_binary` ELFs with are
`bazel_esp_idf`'s, resolved through the hub. It repeats the `rules_foreign_cc` `tools` tags and
registers the hub from its root, as every consumer that wants host/exec builds does
(see *Toolchains and Python* above). `examples/esp_idf_legacy` keeps its own gcc 14.4 `cc` tags
and does not depend on `bazel_esp_idf`.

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
