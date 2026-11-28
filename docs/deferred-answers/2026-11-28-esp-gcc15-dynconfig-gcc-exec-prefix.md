# 2026-11-28 — The esp gcc 15 dynconfig compiler resolves its install prefix absolutely, so every compile fails Bazel's absolute-path hermeticity check; the toolchain needs a relative `GCC_EXEC_PREFIX`

**Kind:** Technical
**Source:** `docs/1-WIP/2026-11-28-bzlmod-n8-esp-idf-example.md` (PR #10, stack `#bzlmod` node 8/9)
**Asked by:** `/green` row 3 — implementer run, `#yolo`, GLM · flash
**Touches:** `cc/private/hub_repo.bzl` (the suggested change), `examples/esp_idf/MODULE.bazel` (`cc.compiler` `env`)
**Status:** Awaiting supervisor
**Decision:** none — the run stopped on this question (green.md row 3 ⛔, STATUS: question)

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

## What was built on it

Nothing depends on the pick yet. The implementation this node produced is complete and stays as
written: `examples/esp_idf/idf.BUILD` and the `cc.target(copts/cxxopts/linkopts)` in
`examples/esp_idf/MODULE.bazel` need no `GCC_EXEC_PREFIX` — the fix is toolchain-level env, one
declaration. Until it lands, `examples/esp_idf` cannot compile at all (the probe above was run with
`--action_env=GCC_EXEC_PREFIX=…` from the command line and is not part of the committed config).

## To override

- Pick (a): implement the placeholder in `cc/private/hub_repo.bzl` (the env dict is rendered at
  `cc/private/hub_repo.bzl:111` via `repr(env)`; format the values the way `_tool_lines` already
  formats `binary` with `prefix`), add the `env` to `examples/esp_idf`'s `cc.compiler`, re-run
  `BAZEL_STARTUP_OPTS=--nohome_rc tests/run_examples.sh esp_idf`. Roughly a dozen lines of `cc/`
  plus the example line.
- Pick (b): add the launcher in `cc/private/families.bzl`'s `gcc` entry (it currently declares "no
  launchers, no subcommands") and re-run all gcc-family examples (`tests/run_examples.sh`) to
  confirm nothing regressed.
- Pick (c): one line in the example's `MODULE.bazel` (or `.bazelrc`); re-run the example. Note the
  rule violation in the changeset if taken.
