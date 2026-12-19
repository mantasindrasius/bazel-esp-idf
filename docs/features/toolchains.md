# Toolchains and Python

## Overview

`bazel_esp_idf` declares, in its own `MODULE.bazel`, every compiler and interpreter the ESP-IDF
build needs: the Espressif gcc cross-compilers for its four chips, the zig host toolchains, a
hermetic Python 3.12 with the IDF requirements, and the pinned CMake and ninja of the source-path
build. A consumer adds one `bazel_dep` and writes **no `cc` tags of its own** — the chip
toolchains are registered for it.

## Technical Context

### Problem Statement

ESP-IDF firmware needs a chip cross-compiler, a host compiler for build tools, and a Python with
IDF's packages. The reference setup uses the host's gcc, Python, pip and git; this module uses
none of the host's tools (design G5, G6). Without this feature a consumer would re-declare every
toolchain and manage its own Python environment.

### Target Consumers

- **Consumer type**: a Bazel module building ESP-IDF firmware for esp32, esp32c3, esp32c6 or
  esp32h2
- **Integration point**: the consumer's `MODULE.bazel` (`bazel_dep` + one `git_override`, plus
  the `rules_foreign_cc` `tools` tags and the hub registration described under *What a consumer
  writes*); the chip platforms are selected with `platform_binary` / `target_platforms` in
  `BUILD` files

## Requirements

### Core Capabilities

- **Chip gcc toolchains** — Espressif crosstool-NG gcc `esp-15.2.0_20251204` (the ESP-IDF v6.1.1
  toolchain), one compiler per architecture (`xtensa-esp-elf`, `riscv32-esp-elf`), every archive
  pinned with `sha256`, for Linux x86_64, Linux aarch64 and macOS aarch64.
- **One `cc.target` per chip** — freestanding (`-nostdlib`, no host libc), constrained to the
  chip's cpu and `@platforms//os:none`, with the chip's tool prefix:

  | chip | compiler | tool prefix | e_machine |
  |---|---|---|---|
  | esp32 | xtensa gcc | `xtensa-esp32-elf-` | 94 (EM_XTENSA) |
  | esp32c3 | riscv32 gcc | `riscv32-esp-elf-` | 243 (EM_RISCV) |
  | esp32c6 | riscv32 gcc | `riscv32-esp-elf-` | 243 |
  | esp32h2 | riscv32 gcc | `riscv32-esp-elf-` | 243 |

  esp32c3, esp32c6 and esp32h2 share the riscv32 compiler; the chip among them is chosen by IDF
  (`IDF_TARGET`) or the prebuilt libs, not by the compiler.
- **One platform per chip** — `@bazel_esp_idf//esp_idf/platforms:<chip>` (`esp32`, `esp32c3`,
  `esp32c6`, `esp32h2`), the constraint values a successor's firmware rules transition to.
- **zig host toolchains** — zig 0.17.1 targets for the three hosts (`linux_x86_64`,
  `linux_aarch64`, `macos_aarch64`); host binaries and host tools run through these, never a
  host-compiler install.
- **Hermetic Python** — Python 3.12 from `rules_python`, the packages of IDF v6.1.1's
  `requirements.core.txt` resolved against IDF's `espidf.constraints.v6.1.txt`, one fully hashed
  lock per host platform (binary wheels only; pure-Python `esptool` is the one sdist),
  regenerated with `esp_idf/python/update_locks.sh`.
- **`idf_python`** — `@bazel_esp_idf//esp_idf/private:idf_python`, a launcher that runs any IDF
  Python tool through the hermetic interpreter: `idf_python -m module args`,
  `idf_python -c "code"`, `idf_python script.py args`; the flags `-u -B -E -s` are skipped.

### Developer Experience

- A consumer declares no toolchain of its own: the module's `cc` tags land in
  `bazel_cc_hermetic`'s hub scoped as `bazel_esp_idf__<name>` and are registered for the
  consumer.
- A minimal working example lives in `examples/toolchains/` — a consumer with no `cc` tags that
  links a C binary for each of the four chip platforms.

### Hermeticity

No build action sees the host compiler, headers, libc or Python: compilers come from pinned
`bazel_cc_hermetic` archives, Python from `rules_python` toolchains, CMake and ninja from pinned
`rules_foreign_cc` binaries. Workspaces set `--repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`.

## What a consumer writes

```starlark
# MODULE.bazel — a minimal consumer
bazel_dep(name = "bazel_esp_idf", version = "0.0.0")

# bazel_cc_hermetic is not in a registry and an override only works in the root module, so the
# consumer repeats it:
bazel_dep(name = "bazel_cc_hermetic", version = "0.0.0")
git_override(
    module_name = "bazel_cc_hermetic",
    commit = "b7d08c050f69ff80b3ee66dc7b5e1ef5fdaa93e2",
    remote = "https://github.com/mantasindrasius/bazel-cc-hermetic.git",
)

# The chip toolchains are registered by bazel_esp_idf — no cc tags here.

# bazel_esp_idf's rules_foreign_cc tools tags do NOT reach a consumer: a tools tag of a
# non-root module shares the spoke repositories but never registers a toolchain, so the
# rules_foreign_cc defaults would win (cmake 3.31.12 instead of the pinned binary 4.0.7, and
# make/m4/ninja built from source). The consumer's root repeats the tags; the root's tags
# suppress the matching defaults:
tools = use_extension("@rules_foreign_cc//foreign_cc:extensions.bzl", "tools")
tools.cmake(mode = "binary", version = "4.0.7")
tools.ninja(mode = "binary", version = "1.12.1")
tools.make(mode = "noop")
tools.m4(mode = "noop")
tools.pkgconfig(mode = "noop")

# A consumer that wants host/exec builds (rules_foreign_cc's ninja wrapper, for example)
# registers bazel_esp_idf's hub toolchains from its root, so these registrations precede
# rules_cc's autoconf fallback — which, with no host compiler detected, cannot build:
cc = use_extension("@bazel_cc_hermetic//cc:extensions.bzl", "cc")
use_repo(cc, "cc_toolchains")
register_toolchains("@cc_toolchains//:all")
```

Notes on this surface:

- **The `tools` tags are the consumer's.** `bazel_esp_idf` declares the same tags so its own
  build sees the pinned cmake and ninja, and `tools.explicit()` cannot be used from it —
  `bazel_esp_idf` is a non-root module in every consumer workspace, and `tools.explicit()` is
  root-only. Registration is the root's: a consumer wanting this exact cmake and ninja repeats
  the tags above.
- **`register_toolchains("@cc_toolchains//:all")` is also how the chip toolchains reach a
  consumer's builds.** `bazel_esp_idf`'s own registrations cover consumers that register
  nothing; the explicit registration keeps host/exec toolchain resolution on the hub toolchains
  instead of `rules_cc`'s fallback.

## API

- `@bazel_esp_idf//esp_idf/platforms:<chip>` — one `platform` per chip (cpu constraint +
  `@platforms//os:none`).
- `@bazel_esp_idf//esp_idf/private:idf_python` — the hermetic IDF Python launcher.
- `esp_idf/chips.bzl` — `CHIPS`, the one table of per-chip data (arch, gcc, tool prefix, cpu
  constraint, QEMU machine, libs package, bootloader offset).
- `esp_idf/python/update_locks.sh [--check]` — regenerates the per-host locks with `uv pip
  compile --generate-hashes --only-binary :all: --no-binary esptool`; `--check` diffs and exits 1
  on change (a CI step — it needs `uv` and network).

## Integration Example

`examples/toolchains/` is the working consumer: `bazel_dep(bazel_esp_idf)` plus the setup above,
a plain-C `cc_binary` (no IDF), and one `platform_binary` per chip platform checked through
ELF-machine tests.

## Acceptance Criteria

### Functional
- ✅ **Completed**: a consumer with no `cc` tags links a C binary for each of the 4 chip
  platforms (e_machine 94 / 243) — `examples/toolchains`, 4 ELF-machine tests green in `test //...`
  and `test -c opt //...`
- ✅ **Completed**: `idf_python` runs `-m`, `-c` and script forms with the locked packages —
  `//esp_idf/private:idf_python_test`
- ✅ **Completed**: every lock is fully hashed and the same package set on the 3 hosts, with
  `esptool` present — `//esp_idf/python:locks_test`
- ✅ **Completed**: `CHIPS` table values — `//esp_idf:chips_test`
- ✅ **Completed**: the lock set matches the inputs — `esp_idf/python/update_locks.sh --check`
  as a CI step

### Hermeticity
- ✅ **Completed**: no build action uses the host compiler or host Python — every toolchain comes
  from a pinned archive (`bazel_cc_hermetic` gcc/zig, `rules_python` 3.12, `rules_foreign_cc`
  cmake 4.0.7 / ninja 1.12.1 binaries)

## Dependencies

- `bazel_cc_hermetic` (git_override pin `b7d08c050f69ff80b3ee66dc7b5e1ef5fdaa93e2`) — provides
  the `cc` extension that declares the gcc and zig toolchains
- `rules_python` 2.5.0 — the Python toolchain and `pip.parse` hub
- `rules_foreign_cc` 0.17.0 — the cmake/ninja `tools` extension
- The six gcc archives and three zig archives are pinned by `sha256` in the root `MODULE.bazel`

## Related Documentation
- [Architecture](../architecture.md)
