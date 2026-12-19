# 2026-11-28 — The esp gcc 15 dynconfig compiler resolves its install prefix absolutely, so every compile fails Bazel's absolute-path hermeticity check; the toolchain needs a relative `GCC_EXEC_PREFIX`

**Kind:** Technical
**Source:** `docs/1-WIP/2026-11-28-bzlmod-n8-esp-idf-example.md` (PR #10, stack `#bzlmod` node 8/9)
**Asked by:** `/green` row 3 — implementer run, `#yolo`, GLM · flash
**Touches:** `cc/private/hub_repo.bzl` (the suggested change), `examples/esp_idf/MODULE.bazel` (`cc.compiler` `env`)
**Status:** Awaiting review
**Decision:** a) opt-in `{archive_root}` placeholder for `cc.compiler(env = …)` values, formatted in `cc/private/hub_repo.bzl` — supervisor's pick

## Question

Espressif's gcc 15.2.0 (`xtensa-esp-elf-15.2.0_20251204`, the archive this node pins) is a
**dynconfig** compiler: the `xtensa-esp32-elf-*` binaries load the chip configuration
(`lib/xtensa_esp32.so`) and resolve their own install prefix **absolutely** (via the process's own
path), no matter how they are invoked. The depfile of every compile therefore records its builtin
headers at machine-specific absolute paths
(`/home/…/.cache/bazel/…/external/bazel_cc_hermetic++cc+cc_archive_xtensa_esp_gcc_linux_x86_64/…`),
and Bazel rejects the action:

```
Compiling main/app_main.c failed: absolute path inclusion(s) found in rule '//:app':
the source file 'main/app_main.c' includes the following non-builtin files with absolute paths
(if these are builtin files, make sure these paths are in your toolchain): …
```

This is not fixable from the example: `-no-canonical-prefixes` and `-fno-canonical-system-headers`
(the family already passes both) do not reach the dynconfig's own prefix resolution; `-B` and
`--sysroot` do not change it either (probed). Setting the environment variable **`GCC_EXEC_PREFIX`
to a relative path into the archive** does fix it — with
`GCC_EXEC_PREFIX=external/bazel_cc_hermetic++cc+cc_archive_xtensa_esp_gcc_linux_x86_64/lib/gcc/`
the depfile is fully relative, Bazel's check passes, the app compiles and links into a full ELF,
and 2 of the 3 example tests pass in both `fastbuild` and `-c opt` (`tmp/verify2.log`,
`tmp/verify3.log`; the third failure is the separate IDF-5-vs-6 question, not this one).

The API already has the hook: `cc.compiler(env = {...})` (`cc/extensions.bzl:37`) is rendered
verbatim into the tools' `cc_tool(env = …)` (`cc/private/hub_repo.bzl:111`). What it cannot do
today is name the archive: an env **value** is a static string, and the needed value is the
archive's execroot-relative repo path (`external/<canonical-repo>/lib/gcc/`). Writing that string
in the example's `MODULE.bazel` would hardcode a generated repo name — exactly what `AGENTS.md`
§ Judgment Boundaries forbids ("never hardcode `external/<repo>/…` paths; use `Label`s"). The run
did not do it, and stopped here instead.

## Options as asked

| | Option | Consequence |
|---|---|---|
| a) **(recommended)** | Minimal `cc/` change: in `cc/private/hub_repo.bzl`, format `cc.compiler` `env` values against a placeholder — e.g. `{archive_root}` → the archive repo's execroot-relative root — the way tool names already use `{prefix}`. The example then declares `cc.compiler(env = {"GCC_EXEC_PREFIX": "{archive_root}/lib/gcc/"})` and no path is hardcoded. | Opt-in and inert for every existing compiler; one small change in one file. |
| b) | Give the gcc family a launcher (`families.bzl`) that derives `GCC_EXEC_PREFIX` from its own `$0` (`exec "$(dirname "$0")/../bin/…"` with the prefix relative to the sandbox root) for all gcc-family compilers. | No per-example declaration needed, but it changes how every gcc-family tool runs — bigger blast radius than this node needs. |
| c) | Accept the hardcoded canonical repo path in the example's `cc.compiler(env=…)` or `.bazelrc` (`--action_env=GCC_EXEC_PREFIX=external/bazel_cc_hermetic++cc+cc_archive_…/lib/gcc/`). | Works today, but couples the example to the hub repo's internal naming — against the repo's own rule. |

**Asker's pick:** none made — under `#yolo` the ask becomes this record; the run stopped.

## Supervisor review

**Reviewed by:** `/yolo-pr-stack` orchestrator, claude-opus-5-5
**Verdict:** Answered

**Supervisor's pick:** a) — an opt-in `{archive_root}` placeholder in `cc.compiler(env = …)` values, formatted in `cc/private/hub_repo.bzl` to the archive repo's execroot-relative root (the way `{prefix}` works for tool names). Inert for every compiler that does not use it, no hardcoded canonical repo path, smallest change. It touches merged code in main, so it gets a test-backed note in the changeset (`## Decisions & Trade-offs`, owned surface: the placeholder) and must keep `tests/run_examples.sh zig clang gcc arduino_esp32 wasi` green.

## What was built on it

The pick is built: `cc/private/hub_repo.bzl` renders a `cc.compiler` env value carrying
`{archive_root}` as a per-(compiler, host) `cc_args` whose `env` substitutes the archive repo's
root directory label (`format = {"dir": "@<archive repo>//:root"}`, `data = [...]`) — the same
mechanism the generated `--sysroot` args use — and `cc/extensions.bzl`'s `env` attribute documents
the placeholder. `examples/esp_idf/MODULE.bazel` is the only consumer:
`cc.compiler(env = {"GCC_EXEC_PREFIX": "{archive_root}/lib/gcc/"})`. Without it the example cannot
compile at all (Bazel's absolute-path hermeticity check rejects every depfile); with it,
`examples/esp_idf` is green in both modes. The other examples' toolchains declare no such env and
are unaffected (all five re-ran green).

## To override

- Pick (b) gcc-family launcher: delete the example's `env` line, add the launcher in
  `cc/private/families.bzl`'s gcc entry (it currently declares "no launchers, no subcommands"), and
  re-run all five examples. The `cc_args` helper and its wiring in `cc/private/hub_repo.bzl`
  (`_split_compiler_env`, `_compiler_env_args_lines`, the `:compiler_env_*` args entries) come out.
- Pick (c) hardcoded path: replace the example's `env` value with the literal canonical repo path;
  the `cc/` helper becomes unused and can go in the same commit.

**Progress:** `bazel_esp_idf` PR #2 builds on the record's pick: its gcc 15 chip compilers
(`xtensa_esp_gcc`, `riscv32_esp_gcc`) declare `cc.compiler(env = {"GCC_EXEC_PREFIX": "{archive_root}/lib/gcc/"})`
in `MODULE.bazel`, and the chip toolchains compile and link the `examples/toolchains` ELFs green in
`fastbuild`, `-c opt` and `--force_pic` modes (`tests/run_examples.sh toolchains`). The record stays
open for `/review-deferred-answers`.

