# Initial Discovery: Bootstrap bazel_esp_idf — root module, the moved example on git_override, CI (#esp-idf n1)

**Changeset**: [2026-12-19-esp-idf-n1-bootstrap.md](./2026-12-19-esp-idf-n1-bootstrap.md)
**Date**: 2026-12-19
**Passes**: 2

## Combined Conclusions

- **n1's job is to make the repo a module and keep the moved example green.** Nothing else in the
  repo builds; every later node compiles against the root module n1 creates.
- **An empty root does not pass `bazel build //...`.** A root with only `MODULE.bazel` (and
  `.bazelversion`, `.bazelrc`, `.bazelignore`) fails with `ERROR: no targets found beneath ''`, and
  `bazel test //...` cannot start (Exploration 2). The root needs at least one real rule target and
  one real test.
- **The example changes only its override.** `local_path_override(path = "../..")` →
  `git_override(bazel_cc_hermetic, commit = c924475…)`; archives, app and tests stay (the IDF-5
  pair the open deferred answer picked).

### From the whole-work exploration (Exploration 1)

- **The repo holds no Bazel module yet.** `main` (`1b3b6d4`) has the agent tooling (`.agents/`,
  `AGENTS.md`, `CLAUDE.md`), the docs skeleton, `scripts/check-unwrapped-wip.sh`,
  `.github/workflows/docs-wip-wrap-check.yml`, the approved design and plan under
  `docs/superpowers/`, and the filter-repo history of the moved example. There is **no root
  `MODULE.bazel`, `.bazelversion`, `.bazelrc`, `.bazelignore`, `tests/run_examples.sh`, `ci.yml`
  or `forcebuild.yml`**. So `bazel build //...` in the root cannot run today, and every successor of
  n1 compiles against the root module n1 creates.
- **The moved example is broken in its new home.** `examples/esp_idf_legacy/MODULE.bazel` still has
  `local_path_override(module_name = "bazel_cc_hermetic", path = "../..")`, which now points at
  this repo's root (no `MODULE.bazel`). Its 3 tests (`app_elf_machine_test`, `app_symbols_test`,
  `app_entry_test`) passed in `bazel_cc_hermetic` at `c924475` (`examples/esp_idf`), on the
  arduino-esp32 **3.3.13** pair (ESP-IDF 5.5.6, gcc `esp-14.4.0_20261030`); its
  `run_examples.modes` runs `test //...` and `test -c opt //...` (no `--force_pic`). It uses
  `@bazel_cc_hermetic//tests/checks:elf_machine.sh` and its own `tests/elf_symbols.sh`,
  `tests/elf32_entry.sh`, and the hand-written `idf.BUILD` (562 lines) for `@esp_idf`.
- **`bazel_cc_hermetic` accepts `cc` tags only from the root module** (`cc/extensions.bzl`
  `_cc_impl`, the `if mod.is_root: continue … fail("cc: module '{}' is not the root module…")`
  loop). That is the external blocker H1 (`feat(cc): cc tags from non-root modules, scoped per
  module, with cc.exclude_module`). Until H1 is merged and pinned, a consumer of `bazel_esp_idf`
  whose `bazel_esp_idf` declares `cc` tags fails at module resolution. `git_override` takes effect
  in the **root** module only: every example workspace must carry its own
  `git_override(bazel_cc_hermetic)`, and so must the consumer documentation.
- **The reusable `bazel_cc_hermetic` pieces** (read at `c924475`, read-only): `ci.yml` (jobs
  `extension-errors`, `root`, `discover`, `example` matrix over `examples/*/MODULE.bazel`, Bazelisk
  v1.31.0 pinned by sha256, repo-cache keyed on lock files), `forcebuild.yml` (dispatches
  `ci.yml ci-macos.yml cross-host.yml multi-toolchain.yml`, reports `forcebuild / <workflow>`
  statuses), `tests/run_examples.sh` (POSIX, modes from `run_examples.modes`, default
  `test //...`, `test -c opt //...`, `build --force_pic //...`), `.bazelrc`
  (`common --repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`), `.bazelignore` (`examples`,
  `tests/fixtures`, `.worktrees`), `tests/checks/` (`elf_machine.sh`, `esp_image.sh` — esp32 and
  esp8266 only, `no_host_paths.sh`, `uart_run.sh`), `cc/defs.bzl` (`platform_binary`,
  `cc_target_binary`, `cc_target_test`).
- **The spike proved the source path** (`/tmp/…/spike/ws`, throwaway, Linux x86_64): `rules_foreign_cc`
  0.17.0 `cmake()` in the host configuration with `generate_crosstool_file = False`, cleared
  `CMAKE_AR/RANLIB/*_FLAGS/*_LINKER_FLAGS`, `-GNinja`, `install = False`, a `postfix_script` that
  copies `hello_world.elf/.bin`, `bootloader/bootloader.bin`, `partition_table/partition-table.bin`
  from `$$BUILD_TMPDIR`; `PYTHON` = an `idf_python` `py_binary` (17 lines: skips `-u -B -E -s`,
  handles `-m`, `-c`, `script.py`), `PYTHON_DEPS_CHECKED=1`, env `IDF_PATH`,
  `IDF_COMPONENT_MANAGER=0`, `IDF_SKIP_CHECK_SUBMODULES=1`, `PATH` = ninja dir + gcc `bin/` +
  `/usr/bin:/bin`. The spike used `external/<repo>` paths and a `new_local_repository` for IDF —
  both forbidden in the module (Labels only, pinned `http_archive`). IDF found `/usr/bin/git` (must
  be hidden). `rules_foreign_cc` needs `tools.explicit()`, binary cmake 4.0.7 / ninja 1.12.1, noop
  make/m4/pkgconfig and a hermetic host cc toolchain (zig 0.17.1, `x86_64-linux-gnu.2.28`) for its
  ninja wrapper; it fails for an xtensa target platform ("target_arch is unknown").
- **The Python lock** of the spike: `uv pip compile --python-version 3.12 --python-platform
  x86_64-manylinux_2_28 --generate-hashes -c constraints.txt requirements.in`, 62 packages;
  `requirements.in` = IDF `tools/requirements/requirements.core.txt`; constraints =
  `espidf.constraints.v6.1.txt` without `--` lines.
- **Pinned archives** (IDF v6.1.1 `tools/tools.json`, recommended versions):
  - xtensa gcc `esp-15.2.0_20251204`: x86_64-linux-gnu `3d50f5cd…02b8`, aarch64-linux-gnu
    `c8a82550…ce1c`, aarch64-apple-darwin `68d3fb1e…1941`;
  - riscv32 gcc `esp-15.2.0_20251204`: x86_64-linux-gnu `ace5aae6…01cf`, aarch64-linux-gnu
    `90cccb3e…70bf`, aarch64-apple-darwin `0869d108…768d`;
  - Espressif QEMU `esp_develop_9.2.2_20260417` (prebuilt — **not** used, needs 14+ host libs;
    built from source in n4 instead).
  - IDF `esp-idf-v6.1.1.zip` sha256 `07572e75dd4ea96aea493af1614f3314ea90c5e205259b485d2c809e8d45986d`.
  - Full URLs and sha256 are in Exploration 1 below.
- **Records in the path:** `docs/todo/` and `docs/code-issues/` are empty (only `.gitkeep`;
  nobody has analysed this code yet). Two open deferred answers came with the move:
  `docs/deferred-answers/2026-11-28-esp-idf-generation-idf5-vs-idf6.md` (Product; the legacy
  example pinned to the IDF-5 3.3.13 pair — superseded when n6 deletes `examples/esp_idf_legacy`
  and moves the example to IDF 6) and
  `docs/deferred-answers/2026-11-28-esp-gcc15-dynconfig-gcc-exec-prefix.md` (Technical; the
  `{archive_root}` placeholder in `cc.compiler(env)` — n2 builds on it for every gcc 15 compiler;
  the approved design §7.1 prescribes the same env).
- **Review Focus owners** (plan § Review Focus): RF1 sdkconfig/chip mismatch → n3; RF2 two chips in
  one build → n7; RF3 PATH-stripped host (no git/python3/cmake/ninja) → n3; RF4 action re-runs only
  on its inputs → n3; RF5 managed components without sdkconfig → n8.

## Exploration 1: repo state, the moved example, bazel_cc_hermetic reference, the spike — 2026-12-19

**Agent**: parent Grep/Glob/Read (Bash `cat`/`sed`/`grep`/`git show`)
**Scope**: what exists in `bazel-esp-idf` `main`; which `bazel_cc_hermetic` files the bootstrap
adapts; which spike facts the rules must keep

### Sequence

1. `git ls-files` in the repo (minus `.agents/`) — what `main` holds.
2. Read `AGENTS.md`, `README.md` — project rules, toolchain table, docs layout.
3. Read `examples/esp_idf_legacy/{MODULE.bazel,BUILD.bazel,.bazelrc,.bazelversion,run_examples.modes}`,
   head of `idf.BUILD`, `main/app_main.c`, head of `tests/elf_symbols.sh` — the moved example.
4. Read `docs/deferred-answers/*.md` heads; `ls docs/todo docs/code-issues` — the records.
5. `git show c924475:<file>` from `bazel_cc_hermetic` (read-only) for `.github/workflows/ci.yml`,
   `.github/workflows/forcebuild.yml`, `tests/run_examples.sh`, `.bazelrc`, `.bazelignore`,
   `MODULE.bazel`, `tests/checks/{BUILD.bazel,esp_image.sh,elf_machine.sh,no_host_paths.sh}`,
   `cc/extensions.bzl` (lines 240–312), `cc/defs.bzl` (symbol list); `git ls-tree` of
   `tests/checks/` and `.github/workflows/`.
6. Read the spike workspace `MODULE.bazel`, `BUILD.bazel`, `idf_python.py`, `.bazelrc`,
   `requirements.in`, head of `requirements_lock.txt`.
7. Parse `esp-idf-v6.1.1/tools/tools.json` (spike download) for the recommended gcc and QEMU
   archives on the 3 hosts.
8. Read the design `docs/superpowers/specs/2026-12-19-bazel-esp-idf-design.md` and the plan
   `docs/superpowers/plans/2026-12-19-bazel-esp-idf-plan.md`.

### Grep / glob

| Tool | Pattern / glob | Path scope | Notable hits |
|------|----------------|------------|--------------|
| git ls-files | all | repo | `examples/esp_idf_legacy/*` (11 files), `scripts/check-unwrapped-wip.sh`, `.github/workflows/docs-wip-wrap-check.yml`, `docs/**`; no `MODULE.bazel` at the root |
| git ls-tree | `tests/checks/`, `.github/workflows/` | `bazel_cc_hermetic@c924475` | `elf_machine.sh`, `esp_image.sh`, `no_host_paths.sh`, `uart_run.sh`, …; `ci.yml`, `ci-macos.yml`, `cross-host.yml`, `multi-toolchain.yml`, `forcebuild.yml`, `docs-wip-wrap-check.yml` |
| grep | `def \|^[a-z_]* = ` | `bazel_cc_hermetic@c924475:cc/defs.bzl` | `platform_binary` (l.84), `cc_target_binary` (l.105), `cc_target_test` (l.123) |
| ls | `docs/todo docs/code-issues docs/deferred-answers` | repo | todo, code-issues empty; 2 deferred answers |

### Inspected files

#### `examples/esp_idf_legacy/MODULE.bazel`

**Why**: what the bootstrap must change so the example resolves in its new home
**Excerpt**:

```starlark
module(name = "example_esp_idf")

bazel_dep(name = "bazel_cc_hermetic", version = "0.0.0")
local_path_override(
    module_name = "bazel_cc_hermetic",
    path = "../..",
)
…
cc.archive(name = "xtensa_esp_gcc", host = "linux-x86_64",
    sha256 = "d7b9ee77762856423645c17a72d83d6cb143ae3c33ccc921138e9cd4cb69dd8c",
    urls = [".../esp-14.4.0_20261030/xtensa-esp-elf-14.4.0_20261030-x86_64-linux-gnu.tar.gz"])
cc.compiler(name = "xtensa_esp_gcc", …, env = {"GCC_EXEC_PREFIX": "{archive_root}/lib/gcc/"})
cc.target(name = "esp32", … tool_prefix = "xtensa-esp32-elf-", triple = "xtensa-esp32-elf")
…
http_archive(name = "esp_idf", build_file = "//:idf.BUILD",
    sha256 = "5c560afdcd770345b4714f087d4ec3a3e4a1e7ab0dc078bdab469456974a230e",
    urls = [".../arduino-esp32/releases/download/3.3.13/esp32-libs-3.3.13.zip"])
```

#### `examples/esp_idf_legacy/BUILD.bazel`

**Why**: the 3 tests that are n1's V2 baseline
**Excerpt**:

```starlark
CHECKS = "@bazel_cc_hermetic//tests/checks"
cc_binary(name = "app", srcs = ["main/app_main.c"], deps = ["@esp_idf//:idf"],
    additional_linker_inputs = ["@esp_idf//:ld_scripts"], target_compatible_with = ESP32)
platform_binary(name = "app_esp32", binary = ":app", platform = ":esp32")
sh_test(name = "app_elf_machine_test", srcs = [CHECKS + ":elf_machine.sh"], args = ["$(rootpath :app_esp32)", "94"], …)
sh_test(name = "app_symbols_test", srcs = ["tests/elf_symbols.sh"], args = [… "app_main", "call_start_cpu0", "esp_log_write"], …)
sh_test(name = "app_entry_test", srcs = ["tests/elf32_entry.sh"], …)
```

`run_examples.modes`: `test //...` and `test -c opt //...` (an ESP-IDF ELF is not PIE).

#### `examples/esp_idf_legacy/main/app_main.c`

**Why**: what n6 changes when it moves the example to IDF 6
**Excerpt**:

```c
_Static_assert(ESP_IDF_VERSION_MAJOR == 5, "this example expects ESP-IDF 5");
…
ESP_LOGI(kTag, "Hello from ESP-IDF %s", esp_get_idf_version());
```

#### `bazel_cc_hermetic@c924475:cc/extensions.bzl` (l.264–272)

**Why**: the guard H1 removes
**Excerpt**:

```python
def _cc_impl(module_ctx):
    modules = module_ctx.modules
    for mod in modules:
        if mod.is_root:
            continue
        if mod.tags.archive or mod.tags.compiler or mod.tags.target:
            fail("cc: module '{}' is not the root module; only the root module may declare toolchains with cc tags".format(mod.name))
```

#### `bazel_cc_hermetic@c924475:.github/workflows/ci.yml`

**Why**: the template of n1's `ci.yml`
**Excerpt**:

```yaml
on:
  push: {branches: [main]}
  pull_request: {types: [opened, synchronize, reopened, ready_for_review]}
  workflow_dispatch:
jobs:
  root:     # if: not a draft PR; Bazelisk v1.31.0 sha256 37c6c243…4ce1; bazel build //... ; bazel test //... --test_output=errors
  discover: # examples=$(ls -d examples/*/MODULE.bazel | cut -d/ -f2 | jq -R -s -c 'split("\n")[:-1]')
  example:  # matrix over discover; tests/run_examples.sh ${{ matrix.example }}
```

The `extension-errors` job runs `bazel_cc_hermetic`-only scripts and is dropped here.

#### `bazel_cc_hermetic@c924475:.github/workflows/forcebuild.yml`

**Why**: the template of n1's `forcebuild.yml`
**Excerpt**:

```yaml
for wf in ci.yml ci-macos.yml cross-host.yml multi-toolchain.yml; do
  gh workflow run "$wf" --repo "$REPO" --ref "$ref"
  … status pending "forcebuild / $name" …
```

Here the list is `ci.yml` only (later `parity.yml`, n10).

#### `bazel_cc_hermetic@c924475:tests/run_examples.sh`

**Why**: copied as is (POSIX, `BAZEL`, `BAZEL_STARTUP_OPTS`, per-example `run_examples.modes`)

#### `bazel_cc_hermetic@c924475:tests/checks/esp_image.sh`

**Why**: n3 copies it; it knows only `esp32` (16-byte extended header) and `esp8266`
**Excerpt**:

```sh
case "$chip" in esp32) ext=16 ;; esp8266) ext=0 ;; *) echo "unknown chip: $chip"; exit 2 ;; esac
```

esp32c3/c6/h2 images carry the same 16-byte extended header, so the copy accepts them with
`ext=16`.

#### Spike `ws/BUILD.bazel` and `ws/MODULE.bazel`

**Why**: the source-path facts the rules keep
**Excerpt**:

```starlark
cmake(name = "hello_world", lib_source = ":hello_world_srcs", generate_crosstool_file = False,
    build_data = ["@esp_idf//:all", ":idf_python", "@cc_archive_xtensa_esp_gcc_linux_x86_64//:all_files"],
    cache_entries = {"IDF_TARGET": "esp32", "PYTHON_DEPS_CHECKED": "1", "CMAKE_AR": "", "CMAKE_RANLIB": "",
        "CMAKE_EXE_LINKER_FLAGS": "", "CMAKE_SHARED_LINKER_FLAGS": "", "CMAKE_MODULE_LINKER_FLAGS": "",
        "CMAKE_C_FLAGS": "", "CMAKE_CXX_FLAGS": "", "CMAKE_ASM_FLAGS": "",
        "PYTHON": "$$EXT_BUILD_ROOT$$/$(execpath :idf_python)"},
    env = {"IDF_PATH": "$$EXT_BUILD_ROOT$$/external/+new_local_repository+esp_idf",   # spike only: forbidden in the module
        "IDF_COMPONENT_MANAGER": "0", "IDF_SKIP_CHECK_SUBMODULES": "1",
        "PATH": "$$EXT_BUILD_ROOT$$/external/rules_foreign_cc++tools+ninja-1.12.1-linux-x86_64:…/bin:/usr/bin:/bin"},
    generate_args = ["-GNinja"], install = False,
    postfix_script = "mkdir -p $$INSTALLDIR/bin && cp $$BUILD_TMPDIR/hello_world.elf … $$INSTALLDIR/bin/",
    out_binaries = ["hello_world.elf", "hello_world.bin", "bootloader.bin", "partition-table.bin"])
```

```starlark
tools = use_extension("@rules_foreign_cc//foreign_cc:extensions.bzl", "tools")
tools.explicit()
tools.cmake(mode = "binary", version = "4.0.7")
tools.ninja(mode = "binary", version = "1.12.1")
tools.make(mode = "noop"); tools.m4(mode = "noop"); tools.pkgconfig(mode = "noop")
cc.archive(name = "zig", host = "linux-x86_64", sha256 = "3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a",
    strip_prefix = "zig-x86_64-linux-0.17.1", urls = ["https://ziglang.org/download/0.17.1/zig-x86_64-linux-0.17.1.tar.xz"])
cc.target(name = "linux_x86_64", compiler = "zig", triple = "x86_64-linux-gnu.2.28", …)
```

#### Spike `ws/idf_python.py`

```python
args = sys.argv[1:]
while args and args[0] in ("-u", "-B", "-E", "-s"):
    args = args[1:]
if args and args[0] == "-m": sys.argv = args[1:]; runpy.run_module(args[1], run_name="__main__", alter_sys=True)
elif args and args[0] == "-c": sys.argv = ["-c"] + args[2:]; exec(compile(args[1], "<string>", "exec"), {"__name__": "__main__"})
else: sys.argv = args; sys.path.insert(0, os.path.dirname(args[0])); runpy.run_path(args[0], run_name="__main__")
```

#### `esp-idf-v6.1.1/tools/tools.json` (recommended versions)

| Tool | Host | URL | sha256 |
|---|---|---|---|
| xtensa-esp-elf `esp-15.2.0_20251204` | linux-amd64 | `https://github.com/espressif/crosstool-NG/releases/download/esp-15.2.0_20251204/xtensa-esp-elf-15.2.0_20251204-x86_64-linux-gnu.tar.xz` | `3d50f5cd5f173acfd524e07c1cd69bc99585731a415ca2e5bce879997fe602b8` |
| | linux-arm64 | `…/xtensa-esp-elf-15.2.0_20251204-aarch64-linux-gnu.tar.xz` | `c8a8255009803036ba3def98a97a7134ee5a8ac5db048425e126fcf07f27ce1c` |
| | macos-arm64 | `…/xtensa-esp-elf-15.2.0_20251204-aarch64-apple-darwin.tar.xz` | `68d3fb1e75c6bb1b88c6a2c74977abd51efd09b560a99149bafdcf403cb21941` |
| riscv32-esp-elf `esp-15.2.0_20251204` | linux-amd64 | `…/riscv32-esp-elf-15.2.0_20251204-x86_64-linux-gnu.tar.xz` | `ace5aae6afe98f754947be043d40173e2e22ace57754b11a394b7238eefa01cf` |
| | linux-arm64 | `…/riscv32-esp-elf-15.2.0_20251204-aarch64-linux-gnu.tar.xz` | `90cccb3ef035f016836dd7c292528b27333a716d42b9361a68005d178c0f70bf` |
| | macos-arm64 | `…/riscv32-esp-elf-15.2.0_20251204-aarch64-apple-darwin.tar.xz` | `0869d1083532c631808543dd802885f02dbe1bb3bd640be0dee827e82ded768d` |
| qemu-xtensa / qemu-riscv32 `esp_develop_9.2.2_20260417` | 3 hosts | `https://github.com/espressif/qemu/releases/download/esp-develop-9.2.2-20260417/…` | prebuilt, not used (host libraries) |

### Findings

- Nothing in the repo builds today; n1 must create the root module before any other node can run
  `bazel build //...`.
- The moved example needs only its override changed (`local_path_override` →
  `git_override(bazel_cc_hermetic, commit = c924475…)`) to resolve again; its tests and archives do
  not change in n1.
- `ci.yml` / `forcebuild.yml` / `run_examples.sh` copy over with small edits (drop the
  `extension-errors` job, dispatch only the workflows this repo has).
- Every source-path fact of the design §7 is confirmed by the spike files; the two things the
  spike did that the module may not do are `external/<repo>` paths and a local IDF checkout.
- `esp_image.sh` must learn the riscv chips (same 16-byte extended header as esp32).

## Exploration 2: does an empty root module pass `bazel build //...`? — 2026-12-19

**Agent**: parent Bash probe in a scratch directory
**Scope**: what n1's root must contain for CI's `root` job (`bazel build //...`, `bazel test //...`)

### Sequence

1. In a scratch dir: `MODULE.bazel` = `module(name = "bazel_esp_idf", version = "0.0.0")`,
   `.bazelversion` `9.3.3`, `.bazelrc` `common --repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`,
   `.bazelignore` `examples`; ran `bazel --nohome_rc build //...`, then `bazel --nohome_rc test //...`.

### Grep / glob

| Tool | Pattern / glob | Path scope | Notable hits |
|------|----------------|------------|--------------|
| bazel | `build //...` | scratch root | `ERROR: no targets found beneath ''` · `Build did NOT complete successfully` |
| bazel | `test //...` | scratch root | `ERROR: Couldn't start the build. Unable to run tests` |

### Inspected files

#### scratch `out.log` (tail)

```
ERROR: no targets found beneath ''
INFO: Elapsed time: 124.430s
ERROR: Build did NOT complete successfully
```

### Findings

The root module needs at least one rule target and one test target before CI's `root` job can
pass. A real test (for example of `tests/run_examples.sh`'s argument handling) is preferred over a
placeholder target.
