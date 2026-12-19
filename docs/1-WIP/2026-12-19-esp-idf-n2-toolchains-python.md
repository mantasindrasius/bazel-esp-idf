# Changeset: Chip gcc and zig host toolchains and the hermetic IDF Python, declared by the module

**Date**: 2026-12-19
**Status**: 🚧 In Progress
**Type**: Feature
**Behaviour**: adds
**Complexity**: 5 — more than one toolchain and platform (xtensa + riscv32 gcc × 3 hosts, zig × 3 hosts, 4 chip platforms), `bazel_dep` changes (`rules_python`, `rules_foreign_cc`, `bazel_cc_hermetic` repin), a consumer-visible module contract (no `cc` tags needed), and an external blocker (H1)

## Workflow

- [wf 1] ✅ 2026-12-19 `/plan-red` Plan — PRD, changeset, initial discovery · PRD + this file @ `4dbc975`
  - [x] Record initial discovery
  - [x] Cross-check docs/todo/ and docs/code-issues/
  - [x] Create/update PRD documentation
  - [x] Create changeset
- [wf 2] ✅ 2026-12-19 `/plan-red` Red — acceptance and failing tests, committed · 7 failing (3 root, 4 in examples/toolchains) — commit 2
  - [x] Build and baseline healthy (Step 7)
  - [x] Create failing acceptance tests
  - [x] Run acceptance tests (verify they fail)
  - [x] TDD Red — write failing unit/integration tests
  - [x] Tests committed with the changeset
- [wf 3] ✅ `/green #glm` Green — implement until every red test passes ·
  - [x] pin git_override(bazel_cc_hermetic) to H1's PR head commit once H1's Green row is ✅
  - [x] Milestone 1: root `MODULE.bazel` — `bazel_dep(bazel_cc_hermetic)` with `git_override` (the H1 pin above); `cc.archive` for xtensa and riscv32 gcc `esp-15.2.0_20251204` on `linux-x86_64`, `linux-aarch64`, `macos-aarch64` (URLs and sha256 from `## Technical Changes`); `cc.compiler` per arch with `env = {"GCC_EXEC_PREFIX": "{archive_root}/lib/gcc/"}`; `cc.target` `esp32`, `esp32c3`, `esp32c6`, `esp32h2` (`freestanding = True`, cpu + `@platforms//os:none`, chip `tool_prefix`); zig 0.17.1 archives × 3 hosts and host targets `linux_x86_64`, `linux_aarch64`, `macos_aarch64`; `register_toolchains` as H1 prescribes for a library module
  - [x] Milestone 2: `esp_idf/chips.bzl` `CHIPS` implemented (replaces the `TODO(pr-2)` stub values)
  - [x] Milestone 3: `esp_idf/platforms/BUILD.bazel` — the 4 platforms, constraints from `CHIPS`
  - [x] Milestone 4: Python — `bazel_dep(rules_python)` 2.5.x, `python.toolchain(python_version = "3.12")`, `pip.parse(hub_name = "idf_pip", …)` once per host lock; `esp_idf/python/requirements.in` (IDF `tools/requirements/requirements.core.txt`), `constraints.txt` (`espidf.constraints.v6.1.txt` without `--` lines), the 3 hashed locks, `update_locks.sh` (`uv pip compile --generate-hashes --only-binary :all: --no-binary esptool` per host; `--check` mode diffs and exits 1 on change)
  - [x] Milestone 5: `esp_idf/private/idf_python.py` + `py_binary` `//esp_idf/private:idf_python` (deps: every `idf_pip` requirement) replaces the `sh_binary` stub
  - [x] Milestone 6: `rules_foreign_cc` 0.17.0 with `tools.explicit()`, `tools.cmake(mode = "binary", version = "4.0.7")`, `tools.ninja(mode = "binary", version = "1.12.1")`, `tools.make/m4/pkgconfig(mode = "noop")`
  - [x] Milestone 7: open question — does `tools.explicit()` in non-root `bazel_esp_idf` reach the consumer? Probe it in `examples/toolchains` (a `cmake` toolchain resolved there must be the binary 4.0.7, not a host-`PATH` cmake). If it does not reach: the consumer `MODULE.bazel` repeats the tags, `README.md` documents them, and a TODO goes under n3's check (n3's source-build rule fails with a message that names the missing tags when it finds the host-`PATH` cmake toolchain). Record the answer in `## Decisions & Trade-offs`
  - [x] Milestone 8: `examples/toolchains/` resolves the chip toolchains with no `cc` tags of its own
  - [x] Milestone 9: CI step in `.github/workflows/ci.yml` that runs `esp_idf/python/update_locks.sh --check` (needs `uv` and network — not a Bazel test)
  - [x] Acceptance: `//esp_idf:chips_test` passes
  - [x] Acceptance: `//esp_idf/private:idf_python_test` passes
  - [x] Acceptance: `//esp_idf/python:locks_test` passes
  - [x] Acceptance: `examples/toolchains` `//:esp32_elf_machine_test` passes
  - [x] Acceptance: `examples/toolchains` `//:esp32c3_elf_machine_test` passes
  - [x] Acceptance: `examples/toolchains` `//:esp32c6_elf_machine_test` passes
  - [x] Acceptance: `examples/toolchains` `//:esp32h2_elf_machine_test` passes
- [wf 4] ⬜ `/pr-wrap #glm` Wrap — validate, clean up, verification, docs, then open the PR ready ·
  - [ ] Verification executed — result recorded
  - [x] repin to bazel_cc_hermetic main after H1 merges (no longer needed — H1 merged before this Green ran; the pin is main's merge commit b7d08c0)
  - [ ] `docs/features/toolchains.md` — create it from the PRD: the chip toolchains, the host toolchains, the Python, what a consumer writes
  - [ ] `docs/architecture.md` — apply the `### Architecture Update`
  - [ ] `README.md` — consumer setup: `bazel_dep(bazel_esp_idf)` plus the `git_override(bazel_cc_hermetic)` a consumer must repeat; the `tools` tags too if Milestone 7 found they do not reach
  - [ ] `docs/changelog/2026-12-19-esp-idf-toolchains-python.md` — the PRD's changelog entry
  - [ ] `docs/changesets/2026-12-19-esp-idf-n2-toolchains-python.md` — the history entry
  - [ ] (optional) `/validate-changes` risk pass — run if the Green row touched files outside `## Affected Files and Docs`

## Initial Discovery

Full codebase exploration that grounded this plan:
[initial-discovery.md](./2026-12-19-esp-idf-n2-toolchains-python-initial-discovery.md).

State A below is distilled from that file. Do not duplicate grep traces or file dumps here.

## Prerequisites

### External blocker

| Item | Verdict | Disposition | Outcome |
|---|---|---|---|
| H1 in `mantasindrasius/bazel-cc-hermetic`: `feat(cc): cc tags from non-root modules, scoped per module, with cc.exclude_module` (PR number not known yet; planned in parallel) | ⛔ Blocking | Today `bazel_cc_hermetic` fails any `cc` tag from a non-root module (`cc/extensions.bzl` `_cc_impl`). This node declares its toolchains in the non-root `bazel_esp_idf`, so its consumer tests (`examples/toolchains`) fail until `git_override` points at a commit with H1. The Green row's first TODO pins H1's PR head; the Wrap row repins to `main` after H1 merges. Interface taken from H1's plan: non-root hub names `<module>__<target>` (for example `bazel_esp_idf__esp32`), root-only `cc.exclude_module(name = …)`. If H1's final interface differs, this node follows it | ✅ **Resolved** — H1 merged into `bazel_cc_hermetic` main; the pin (root `MODULE.bazel` and `examples/toolchains/MODULE.bazel`) is main's merge commit `b7d08c050f69ff80b3ee66dc7b5e1ef5fdaa93e2`. The final interface matched the plan's names (`<module>__<name>`, root-only `cc.exclude_module`, `__` reserved). The Wrap row's repin TODO is ticked done — already on main |

### Deferred TODOs

*(Scanned `docs/todo/`: empty.)*

### Code Issues

*(Scanned `docs/code-issues/`: empty.)*

### Open Deferred Answers

| Record | Verdict | Disposition | Outcome |
|---|---|---|---|
| `docs/deferred-answers/2026-11-28-esp-gcc15-dynconfig-gcc-exec-prefix.md` | ℹ Answered (record stays open) | This node builds further on the record's pick: every gcc 15 `cc.compiler` gets `env = {"GCC_EXEC_PREFIX": "{archive_root}/lib/gcc/"}`. The approved design §7.1 prescribes the same env, so the pick is the developer's design. The record stays open for the developer's review (`/review-deferred-answers`); no command here deletes it | ✅ **Resolved** — H1 merged into `bazel_cc_hermetic` main; the pin (root `MODULE.bazel` and `examples/toolchains/MODULE.bazel`) is main's merge commit `b7d08c050f69ff80b3ee66dc7b5e1ef5fdaa93e2`. The final interface matched the plan's names (`<module>__<name>`, root-only `cc.exclude_module`, `__` reserved). The Wrap row's repin TODO is ticked done — already on main |

## Affected Files and Docs

- **Root module**: `MODULE.bazel` — `bazel_dep`s, `cc` tags, `python`/`pip` tags, `rules_foreign_cc` `tools` tags
- **Rules / data**: `esp_idf/BUILD.bazel` (new), `esp_idf/chips.bzl` (new)
- **Platforms**: `esp_idf/platforms/BUILD.bazel` (new)
- **Python**: `esp_idf/private/BUILD.bazel`, `esp_idf/private/idf_python.py` (new); `esp_idf/python/{BUILD.bazel,requirements.in,constraints.txt,requirements_lock_linux_x86_64.txt,requirements_lock_linux_aarch64.txt,requirements_lock_macos_aarch64.txt,update_locks.sh}` (new)
- **Tests**: `esp_idf/chips_test.bzl`, `esp_idf/private/idf_python_test.sh`, `esp_idf/python/locks_test.sh` (new)
- **Examples**: `examples/toolchains/` (new consumer workspace)
- **CI**: `.github/workflows/ci.yml` — `update_locks.sh --check` step
- **Docs** (at wrap): `docs/features/toolchains.md` (new), `docs/architecture.md`, `README.md`, changelog and changeset history entries

## Related Feature Documentation

- PRD: [PRD-2026-12-19-esp-idf-n2-toolchains-python.md](./PRD-2026-12-19-esp-idf-n2-toolchains-python.md)
- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md) §7.1, §7.2, §7.3
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md) node E2

## Summary

`bazel_esp_idf` declares the Espressif gcc toolchains for its 4 chips, the zig host toolchains and
a hermetic Python 3.12 with the IDF requirements. A consumer adds `bazel_dep(name =
"bazel_esp_idf")` (and the `git_override` for `bazel_cc_hermetic`) and gets all of them with no
`cc` tags of its own. The chip table `CHIPS`, one platform per chip and the `idf_python` launcher
are the surface the later nodes build on.

## Background

The design (§7.1) makes the module, not the consumer, own the toolchains. The source-path build
(n3) runs IDF's CMake in the host configuration and needs the chip compiler `bin/` on `PATH`, a
hermetic host compiler for `rules_foreign_cc`'s ninja wrapper, and a Python that runs IDF's
tools. `bazel_cc_hermetic` accepts `cc` tags only from the root module today; H1 lifts that.

## Scope

- **Toolchains**: xtensa + riscv32 gcc `esp-15.2.0_20251204` for 3 hosts; zig 0.17.1 host targets for 3 hosts
- **Chips**: `CHIPS` table and `//esp_idf/platforms:<chip>` for esp32, esp32c3, esp32c6, esp32h2
- **Python**: `rules_python` 3.12, `idf_pip` hub from 3 hashed locks, `//esp_idf/private:idf_python`
- **rules_foreign_cc**: hermetic `tools` tags
- **Examples**: `examples/toolchains` — a consumer with no `cc` tags
- **Testing**: 3 root tests and 4 example tests passing
- **Docs**: `docs/features/toolchains.md`, `docs/architecture.md`, `README.md` at wrap

## Technical Changes

### State A (Current)

- After n1's Green: a root module `bazel_esp_idf` 0.0.0 with no `bazel_dep`s and no rules,
  `tests/run_examples.sh`, `ci.yml`, and `examples/esp_idf_legacy` on `git_override` to
  `bazel_cc_hermetic@c924475` (its own gcc 14.4 `cc` tags, as root of its own workspace).
- `bazel_cc_hermetic` at `c924475` rejects `cc` tags from a non-root module.
- No chip table, no platforms, no Python.

### State B (Target)

- `bazel_esp_idf`'s `MODULE.bazel` declares, as a non-root-capable module (H1):
  - gcc archives (URLs from IDF v6.1.1 `tools/tools.json`, `strip_prefix` `xtensa-esp-elf` /
    `riscv32-esp-elf`):

    | Archive | Host | sha256 |
    |---|---|---|
    | `xtensa-esp-elf-15.2.0_20251204-x86_64-linux-gnu.tar.xz` | linux-x86_64 | `3d50f5cd5f173acfd524e07c1cd69bc99585731a415ca2e5bce879997fe602b8` |
    | `xtensa-esp-elf-15.2.0_20251204-aarch64-linux-gnu.tar.xz` | linux-aarch64 | `c8a8255009803036ba3def98a97a7134ee5a8ac5db048425e126fcf07f27ce1c` |
    | `xtensa-esp-elf-15.2.0_20251204-aarch64-apple-darwin.tar.xz` | macos-aarch64 | `68d3fb1e75c6bb1b88c6a2c74977abd51efd09b560a99149bafdcf403cb21941` |
    | `riscv32-esp-elf-15.2.0_20251204-x86_64-linux-gnu.tar.xz` | linux-x86_64 | `ace5aae6afe98f754947be043d40173e2e22ace57754b11a394b7238eefa01cf` |
    | `riscv32-esp-elf-15.2.0_20251204-aarch64-linux-gnu.tar.xz` | linux-aarch64 | `90cccb3ef035f016836dd7c292528b27333a716d42b9361a68005d178c0f70bf` |
    | `riscv32-esp-elf-15.2.0_20251204-aarch64-apple-darwin.tar.xz` | macos-aarch64 | `0869d1083532c631808543dd802885f02dbe1bb3bd640be0dee827e82ded768d` |

    (base URL `https://github.com/espressif/crosstool-NG/releases/download/esp-15.2.0_20251204/`)
  - chip targets `esp32` (`xtensa-esp32-elf-`), `esp32c3`, `esp32c6`, `esp32h2`
    (`riscv32-esp-elf-`); zig 0.17.1 host targets `linux_x86_64` (`x86_64-linux-gnu.2.28`, as in
    the spike), `linux_aarch64`, `macos_aarch64`. In the hub they are `bazel_esp_idf__<target>`.
  - `rules_python`: Python 3.12, `pip.parse(hub_name = "idf_pip")` per host lock.
  - `rules_foreign_cc` 0.17.0 `tools`: `explicit()`, cmake 4.0.7 binary, ninja 1.12.1 binary, make
    / m4 / pkgconfig noop.
- `CHIPS` (`esp_idf/chips.bzl`): chip → `struct(arch, gcc, tool_prefix, cpu_constraint,
  qemu_machine, libs_package, bootloader_offset)`:

  | chip | arch | tool_prefix | cpu_constraint | qemu_machine | libs_package | bootloader_offset |
  |---|---|---|---|---|---|---|
  | esp32 | xtensa | `xtensa-esp32-elf-` | `@platforms//cpu:xtensa` | `"esp32"` | `esp32-libs` | `0x1000` |
  | esp32c3 | riscv32 | `riscv32-esp-elf-` | `@platforms//cpu:riscv32` | `"esp32c3"` | `esp32c3-libs` | `0x0` |
  | esp32c6 | riscv32 | `riscv32-esp-elf-` | `@platforms//cpu:riscv32` | `None` | `esp32c6-libs` | `0x0` |
  | esp32h2 | riscv32 | `riscv32-esp-elf-` | `@platforms//cpu:riscv32` | `None` | `esp32h2-libs` | `0x0` |

- `//esp_idf/platforms:<chip>`: `platform(constraint_values = [cpu_constraint, "@platforms//os:none"])`.
  esp32c3, esp32c6 and esp32h2 share the constraints; the toolchain is the same riscv32 gcc for all
  three, and the chip is chosen by IDF (`IDF_TARGET`) or the prebuilt libs, not by the compiler.
- `//esp_idf/private:idf_python`: a `py_binary` that acts as an interpreter: `script.py args`,
  `-m module args`, `-c code`; skips `-u`, `-B`, `-E`, `-s`; deps = every `idf_pip` requirement.
- Locks: `uv pip compile --python-version 3.12 --python-platform <host> --generate-hashes
  --only-binary :all: --no-binary esptool -c constraints.txt requirements.in`. Binary wheels only,
  except pure-Python `esptool` (an sdist). A lock that needs a compiled sdist fails to generate.
  The spike lock for linux-x86_64 had 62 packages.

### Delta (What's Changing)

#### `MODULE.bazel`
- New `bazel_dep`s and tags as in State B. `bazel_cc_hermetic` `git_override` moves from
  `c924475` to H1's head, then to `main` after H1 merges.

#### `esp_idf/chips.bzl`, `esp_idf/BUILD.bazel`, `esp_idf/chips_test.bzl`
- `CHIPS` and its unit test.

#### `esp_idf/platforms/BUILD.bazel`
- 4 platforms.

#### `esp_idf/private/{BUILD.bazel,idf_python.py,idf_python_test.sh}`
- The launcher and its test.

#### `esp_idf/python/*`
- Inputs, 3 locks, `update_locks.sh`, the offline lock test.

#### `examples/toolchains/`
- New consumer: `bazel_dep(bazel_esp_idf)` + `local_path_override(path = "../..")`, its own
  `git_override(bazel_cc_hermetic)`, `bazel_dep`s `platforms`, `rules_cc`, `rules_shell`; **no
  `cc` tags**; `cc_binary(name = "hello")` (plain C, no IDF) and one `platform_binary` per chip
  platform; 4 ELF-machine tests through `@bazel_cc_hermetic//tests/checks:elf_machine.sh`.

### Architecture Update

- **Doc:** `docs/architecture.md` — new section "Toolchains and Python"
- **Update:** the module declares the chip gcc and zig host toolchains through `bazel_cc_hermetic`
  `cc` tags (hub names `bazel_esp_idf__<target>`); `CHIPS` is the one table of per-chip data; one
  platform per chip; Python comes from `rules_python` with one hashed lock per host, and
  `idf_python` is the interpreter every IDF tool runs through.

## Verification

**Method:** V1 fail→pass — 3 root tests and 4 consumer tests.
**Command:** `bazel test //esp_idf/...` in the root; `tests/run_examples.sh toolchains`.
**Before:** recorded 2026-12-19, commit 2 — 7 failing, each for this node's missing implementation.
Baseline before the red step: the root built nothing (`ERROR: no targets found beneath ''` — n1's
skeleton has no targets yet; n1's Implement row owns that); no pre-existing test failures.

- `bazel test //esp_idf/... --test_output=errors` → `Executed 3 out of 3 tests: 3 fail locally.`
  - `//esp_idf:chips_test` (`esp_idf/chips_test.bzl:23`) — `esp32.arch (Expected "xtensa", but got "")` … (the `TODO(pr-2)` placeholder `CHIPS`)
  - `//esp_idf/private:idf_python_test` (`esp_idf/private/idf_python_test.sh:9`) — `FAIL: -m esptool version exited non-zero: idf_python: not implemented (TODO(pr-2))`
  - `//esp_idf/python:locks_test` (`esp_idf/python/locks_test.sh:12`) — `FAIL: no lock files: expected requirements_lock_{linux_x86_64,linux_aarch64,macos_aarch64}.txt`
- `cd examples/toolchains && bazel test //...` → analysis fails: `While resolving toolchains for
  target //:hello (…): No matching toolchains found for types: @bazel_tools//tools/cpp:toolchain_type`
  (no chip toolchain is registered: `bazel_esp_idf` declares no `cc` tags yet), so
  `esp32_elf_machine_test`, `esp32c3_elf_machine_test`, `esp32c6_elf_machine_test`,
  `esp32h2_elf_machine_test` (`examples/toolchains/BUILD.bazel:29`) cannot pass. After the Green
  row adds the tags, they keep failing at module resolution until `git_override` points at H1.
- `bazel build //...` in the root passes with the stubs.
**After:** all 7 pass; `tests/run_examples.sh esp_idf_legacy` still passes.

## Testing Plan

### Testing Strategy

**The PR's tests**: `bazel test //esp_idf/...`; `tests/run_examples.sh toolchains` (new). The
legacy example is not touched. CI runs every example.

**Primary test approach:** a consumer example workspace for the toolchains (the claim is about
what a *consumer* gets), root unit tests for `CHIPS`, `idf_python` and the locks.

**Stubs in pass 2.** `CHIPS` has the 4 keys with placeholder field values marked `TODO(pr-2)`;
`//esp_idf/platforms:<chip>` exist; `//esp_idf/private:idf_python` is an `sh_binary` that exits 1
with "not implemented (TODO(pr-2))". Root `bazel build //...` stays green on stubs alone.

### Testing Options Analysis

#### Option 1: Consumer example + root unit tests (chosen)
**Test level**: Example workspace + root-module tests
**Scope**: toolchain resolution for each chip platform from a consumer with no `cc` tags; the
launcher's 3 call forms; lock integrity offline.
**Assertions**:
- e_machine 94 for esp32, 243 for esp32c3/c6/h2 of a linked ELF
- `idf_python -m esptool version` prints the locked esptool version; `-c "import kconfgen"` exits
  0; `idf_python <script> a b` sees `["<script>", "a", "b"]`; `-u -B -E -s` are skipped
- every lock line `==`-pinned with ≥ 1 `--hash=sha256:`; the same package set on the 3 hosts;
  `esptool` present
- `CHIPS` field values per the State B table

#### Option 2: `update_locks.sh --check` as a Bazel test
**Trade-offs**: needs `uv` and network — not hermetic. It runs as a CI step instead.

### Testing Principles Applied

- Hermetic: no host compiler (`BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`), no host Python.
- Strong assertions on produced bytes (ELF header) and real interpreter output.

## Acceptance Tests

- **Root-module test**: `//esp_idf:chips_test` — the `CHIPS` table values (skylib `unittest`)
- **Root-module test**: `//esp_idf/private:idf_python_test` — the 3 call forms and the skipped flags
- **Root-module test**: `//esp_idf/python:locks_test` — offline lock integrity on 3 hosts
- **Example**: `examples/toolchains` `//:esp32_elf_machine_test` (94)
- **Example**: `examples/toolchains` `//:esp32c3_elf_machine_test` (243)
- **Example**: `examples/toolchains` `//:esp32c6_elf_machine_test` (243)
- **Example**: `examples/toolchains` `//:esp32h2_elf_machine_test` (243)

## Technical Debt & Production Readiness

- The `bazel_cc_hermetic` pin follows H1's PR head until H1 merges; the repin is a Wrap TODO.
- Consumers repeat the `git_override(bazel_cc_hermetic)` until `bazel_cc_hermetic` is in a registry.
- The lock refresh needs network and `uv`; it is a CI step, not a Bazel test.

## Decisions & Trade-offs

- **Red step (pass 2), decided without review:** `//esp_idf/private:idf_python` is an `sh_binary`
  stub, not a `py_binary`, so the red step needs no `rules_python`, locks or Python toolchain; the
  Green row replaces it. The 4 platforms in `esp_idf/platforms/BUILD.bazel` are real (cpu +
  `os:none`) because they are labels successors transition to; their `TODO(pr-2)` asks the Green row
  to give the three riscv32 chips distinct toolchain selection the way `bazel_cc_hermetic`'s hub
  platforms do. The red step added `bazel_dep`s `platforms`, `rules_shell` and (dev) `bazel_skylib`
  to the root — all three already in the module graph through `bazel_cc_hermetic`, so no new
  external dependency. `locks_test` checks the locks offline; `update_locks.sh --check` stays a CI
  step (Milestone 9). `MODULE.bazel.lock` files are not committed by the red step; the Green row
  generates them.
- **Complexity 5 — boundary warning, kept.** Toolchains, platforms and Python are one node because
  each is surface the source path (n3) needs at once, and none is observable alone except through a
  consumer. Splitting Python out would add a node with no consumer until n3.
- **The idf_python stub is an `sh_binary`.** Keeps the label executable for n3's stubs without
  adding `rules_python` and generating locks in the red commit.
- **One riscv32 toolchain for 3 chips.** esp32c3/c6/h2 share the compiler; the chip is an IDF or
  libs-package input, not a compiler one.
- **Lock check is offline in Bazel, online in CI.**

- **Milestone 7, answered: the `tools` tags do NOT reach the consumer — it repeats them.** Probed in `examples/toolchains` with a `cmake()` target whose `CMakeLists.txt` fails unless `CMAKE_VERSION` is exactly 4.0.7 (run by the example's `build --force_pic //...` run_examples mode). With only `bazel_esp_idf`'s non-root tags in the graph, the build resolved the rules_foreign_cc defaults — cmake binary 3.31.12 plus make/m4/ninja built from source (and the m4 source build does not compile against the zig host toolchain's glibc 2.28 floor). rules_foreign_cc 0.17.0's `tools` extension publishes a spoke for every module's tag, but only the root's tags and rfcc's own defaults land in the registered `@rules_foreign_cc_toolchains//:all`; a non-root tag never registers, never suppresses a default. `tools.explicit()` is root-only and would fail module resolution from `bazel_esp_idf` (it is a non-root module in every consumer). The consumer root repeats the tags (cmake binary 4.0.7, ninja binary 1.12.1, make/m4/pkgconfig noop) and they then suppress the defaults ("root wins"); the probe builds with cmake 4.0.7 + ninja 1.12.1. The Wrap row documents the repetition in `README.md`, and n3's check TODO (source-build rule must fail naming the missing tags when it finds a host-PATH cmake) still applies.
- **The example registers the hub toolchains from its root.** rules_cc 0.2.28 registers its autoconf fallback toolchains unconditionally, and exec-config toolchain resolution (`for tool` — the rules_foreign_cc ninja wrapper) reached them before `bazel_esp_idf`'s non-root registrations, kicking off a hopeless no-host-compiler autoconf build. The example root declares no `cc` tags — it `use_repo`s the cc extension and calls `register_toolchains("@cc_toolchains//:all")` so its (root-first) registrations precede rules_cc's. A consumer of `bazel_esp_idf` that wants host/exec builds should do the same; the Wrap row documents it.
- **One cc.target per chip with bare chip platforms (as planned).** The three riscv32 chips share the riscv32 gcc, so `//esp_idf/platforms:esp32c{3,6,h2}` all match three hub toolchains; Bazel resolves this deterministically and the chip among them is an IDF/libs input, not a compiler one. A per-chip hub constraint value (`target_bazel_esp_idf__<chip>`) could not be written portably anyway — the hub scopes it per workspace, so a label into `@cc_toolchains` from the module's own platform would not resolve in both.
- **rules_python 2.5.0 API:** `pip.parse` has no `requirements_lock_by_platform`; the per-host locks go through `requirements_by_platform = {file: "<os>_<cpu>"}` (comma-separated platform list per file).
- **`update_locks.sh` adds `--no-header`** to the planned `uv pip compile` invocation: uv's autogenerated header embeds the `-o` path, so without it a regenerated lock would differ from the checked-in one on every invocation path and `--check` could never pass.
- **`esp_idf/python/requirements.in` is IDF v6.1.1's `tools/requirements/requirements.core.txt` verbatim; `constraints.txt` is `espidf.constraints.v6.1.txt`** (IDF ships it on dl.espressif.com, not in the repo) with its `--` lines dropped. The locks resolve esptool 5.7.0, matching the launcher test's expectation.

## Inherited Dependencies — do not implement here

| Symbol / module | Owned by | State during this PR's green | What this PR does |
|---|---|---|---|
| root module (`MODULE.bazel` `module()`, `.bazelrc`, `.bazelignore`, `.bazelversion`) | n1 | real after n1's Green | adds its tags to it |
| `tests/run_examples.sh`, `ci.yml` | n1 | real after n1's Green | runs `examples/toolchains` through it; adds the lock-check CI step |
| `cc` tags from non-root modules | H1 (external, `bazel_cc_hermetic`) | not merged; pinned by PR head | uses the interface; does not change `bazel_cc_hermetic` |

**Greenable independently?** no — needs n1 green (root module, runner, CI) and H1 pinned.

## Stack Context

**Stack**: bazel_esp_idf · slug **`#esp-idf`** — this PR is **2 of 10** · [#2](https://github.com/mantasindrasius/bazel-esp-idf/pull/2)
**Branch**: `pr-2-esp-idf` · **Base**: `origin/main` (pr-1-esp-idf merged as #1; GitHub retargeted this PR to main and the branch was rebased onto main's merge commit `c17318f`)
**Successor**: `pr-3-esp-idf`. This PR's own GitHub URL is recorded here after submit.
**Kind**: feature · behaviour-adds — the `Type` from the header
**Workflow**: preset `feature` · planned by `/plan-red` · pass-2 = stubs for the owned surface + failing tests — the rows themselves are this changeset's `## Workflow`

Why the boundary falls here: everything the module declares that is not a rule — compilers,
platforms, Python, the `rules_foreign_cc` tools — and that every later node resolves.

### Owned API surface

- `MODULE.bazel` toolchain, Python and `rules_foreign_cc` tags; the `bazel_cc_hermetic` pin
- `esp_idf/chips.bzl` `CHIPS`
- `//esp_idf/platforms:esp32`, `:esp32c3`, `:esp32c6`, `:esp32h2`
- `//esp_idf/private:idf_python` and `esp_idf/private/idf_python.py`
- `esp_idf/python/*` (inputs, locks, `update_locks.sh`)
- `examples/toolchains/`
- The consumer-visible fact: no `cc` tags needed

### Green wave

**Wave:** 2 of 8
**Node:** n2
**Concurrent with:** none — this node is alone in its wave
**Blocks:** n3 (chip toolchains, `CHIPS`, platforms, `idf_python`, `rules_foreign_cc` tools), n6 (chip toolchains, `CHIPS`)

Real dependency edges, as opposed to the branch line:

    n1 → n2    n2 → n3, n6    n3 → n4, n5, n6    n4 → n6, n7    n6 → n7, n8    n8 → n9    n1…n9 → n10

### Greenable independently?

**no — blocked by n1** (`pr-1-esp-idf`): the root module, `tests/run_examples.sh` and CI must
exist; and by the external H1: `examples/toolchains` tests stay red until `git_override` points at
H1's head. A test still red for that reason is blocked, not a failure.

### Trunk-merge safety

**When this PR merges alone:** `bazel build //...` and `bazel test //...` in the root pass;
`examples/esp_idf_legacy` is its own root and declares its own gcc 14.4 tags, so it is unchanged
(`tests/run_examples.sh esp_idf_legacy`); `examples/toolchains` is new and green. It must not merge
while `bazel_cc_hermetic` is pinned to an unmerged H1 head — the Wrap row's repin (or its recorded
deferral) decides that.

## References

- Design: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
- Plan: [2026-12-19-bazel-esp-idf-plan.md](../superpowers/plans/2026-12-19-bazel-esp-idf-plan.md)
- H1 (`mantasindrasius/bazel-cc-hermetic`): `feat(cc): cc tags from non-root modules, scoped per module, with cc.exclude_module`
