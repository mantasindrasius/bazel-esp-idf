# bazel_esp_idf Implementation Plan

> **For agentic workers:** this repo family uses the PR-stack workflow (`AGENTS.md` § Development
> Flow, `pr-stack` and `pr-lifecycle` skills). Each node below becomes one PR with its own
> changeset, opened by `/plan-pr-stack` (`bazel-esp-idf`) or `/plan-red` (`bazel_cc_hermetic`).
> The changeset holds the node's step-level TDD rows. This plan fixes what those changesets must
> agree on: node boundaries, kinds, waves, interfaces between nodes, and the proof of each node.

**Goal:** Move ESP-IDF support out of `bazel_cc_hermetic` into the new module `bazel_esp_idf`,
with hermetic Bazel rules that build ESP-IDF v6.1.1 firmware (prebuilt path and source path) and
CI that boots it in QEMU.

**Architecture:** `esp_idf_firmware` takes one of two paths. Without `sdkconfig`, it links natively
against the arduino-esp32 4.0.0 prebuilt libs. With `sdkconfig`, a `rules_foreign_cc` `cmake()`
action runs in the host configuration and runs the real IDF build. Both paths return
`EspIdfFirmwareInfo`, which the flash, monitor, QEMU and parity targets use.
`bazel_cc_hermetic` provides all compilers (chip gcc + zig host). `rules_python` provides Python.

**Tech Stack:** Bazel 9.3.3 (bzlmod), bazel_cc_hermetic, rules_foreign_cc 0.17.0, rules_python
2.5.x (Python 3.12), ESP-IDF v6.1.1, Espressif gcc `esp-15.2.0_20251204`, Espressif QEMU
`esp-develop-9.2.2-20260417`, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-19-bazel-esp-idf-design.md` (the design). Every node's
changeset links it.

## Global Constraints

- ESP-IDF **v6.1.1**: `https://github.com/espressif/esp-idf/releases/download/v6.1.1/esp-idf-v6.1.1.zip`, sha256 `07572e75dd4ea96aea493af1614f3314ea90c5e205259b485d2c809e8d45986d`.
- Prebuilt libs: arduino-esp32 release **4.0.0** `<chip>-libs-4.0.0.zip` (`esp32`, `esp32c3`, `esp32c6`, `esp32h2`).
- gcc `esp-15.2.0_20251204` (xtensa + riscv32). Hosts: `x86_64-linux-gnu`, `aarch64-linux-gnu`, `aarch64-apple-darwin`. The URLs and sha256 come from IDF v6.1.1 `tools/tools.json`. Compiler env: `{"GCC_EXEC_PREFIX": "{archive_root}/lib/gcc/"}`.
- rules_foreign_cc: `tools.explicit()`; `cmake` binary **4.0.7**; `ninja` binary **1.12.1**; `make`/`m4`/`pkgconfig` `noop`.
- Python 3.12. **Binary wheels only**, except pure-Python sdists (today: `esptool`). One hashed lock for each host, from `requirements.core.txt` + `espidf.constraints.v6.1.txt`.
- Chips: esp32, esp32c3 (build + QEMU boot); esp32c6, esp32h2 (build only).
- Never: a host compiler, host Python, host libraries, host git, or an `external/<repo>` path in the rules (use `Label`s). `--repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1` in every workspace.
- Every download is pinned with `sha256` or `integrity`.
- Managed components: source path only.
- The repo must be public before node E1 enables CI (the developer does this).

## Review Focus

1. **The project `sdkconfig` names a different target than `chip`** (for example `CONFIG_IDF_TARGET="esp32c3"` with `chip = "esp32"`) → the build fails at analysis or configure time with a message that names both values, and does not silently build for one of them. Test: E3, `sdkconfig_target_mismatch` failure test.
2. **Two firmwares for different chips in one `bazel build //...`** → each action gets only its own chip's compiler on `PATH`. Test: E5, `//examples/...` builds esp32 and esp32c3 source-path firmware in one invocation, and an ELF-machine check passes on both (94 xtensa, 243 riscv).
3. **The host has no `git`, `python3`, `cmake` or `ninja` on `PATH`** → the build still succeeds and gives the same bytes. Test: E3, CI job step that runs the source-path build in a `PATH`-stripped environment (`env -i PATH=/usr/bin:/bin` on a runner where git was moved away), and compares the `.bin` sha256 with the normal build.
4. **Editing one app source file** → the source-path action runs again. **Editing a file outside the firmware's inputs** → it does not run again. Test: E3, a CI step (a Bazel test cannot see its own action cache): build, touch an unrelated file, build again with `--explain`, and check that no `CMake` action runs again. Then touch `main/hello.c` and check that it does run.
5. **`managed_components` on a firmware without `sdkconfig`** → a clear analysis error that says to add an `sdkconfig`. Test: E7, analysis failure test.

---

## Nodes

Two repos, so there is no single stack:

- **H-series** — PRs in `bazel_cc_hermetic` (ordinary PRs, not a stack).
- **E-series** — one registered `gh stack` in `bazel-esp-idf`, stack slug `#esp-idf`.

### Dependency graph and waves

```
H1 ─────────────┐
E1 ── E2 ── E3 ─┼── E4 ── E5
                │    │
                │    └── E6 ── E7 ── E9 ── E10
                │          (E6 needs E2, E3, E4)
                └── E8 (needs E3)
E1 merged ──> H2
H1 merged ──> E2 (git_override repin)
```

| Wave | E-stack nodes (blockers first) |
|---|---|
| 1 | E1 |
| 2 | E2 (also needs H1 merged) |
| 3 | E3 |
| 4 | E4, E8 |
| 5 | E6, E5 |
| 6 | E7 |
| 7 | E9 |
| 8 | E10 |

Branch order: E1, E2, E3, E4, E8, E6, E5, E7, E9, E10. (E6 comes before E5 in wave 5, because E7, E9 and E10 wait on E6.)

---

### H1 — `bazel_cc_hermetic`: `cc` tags from non-root modules  ·  Feature  ·  wave: independent

**Delivers:** A non-root module may declare `cc.archive`, `cc.compiler` and `cc.target`. Their names are scoped to the declaring module in the hub, so two modules cannot collide. The root still chooses what it registers, and it can turn off a library module's toolchains.

**Files:** `cc/extensions.bzl` (remove the guard at lines 267-272; scope the names), `cc/private/hub_repo.bzl` (scoped names in the hub, `targets.bzl`), `tests/extension_errors/` (new fixtures), a new example `examples/library_module/` (a local module that declares a target, used by a root), and the docs through `docs/1-WIP/`.

**Interfaces (produces):**
- The `cc` tags are accepted from any module.
- Hub target name for a non-root module's target: `<module_name>__<target>`. A root target keeps its bare name. The `TARGETS` dict in `@cc_toolchains//:targets.bzl` contains both.
- A new root-only tag, `cc.exclude_module(name = "<module>")`. It drops every toolchain of that module from registration.
- The `@cc_toolchains//:all` registration includes non-root modules' toolchains unless they are excluded.

**Proof (V1):** `examples/library_module`: the root builds a binary for the library module's target, and an ELF-machine check passes. Failure fixtures:
- two modules declare the same target name and the build still works (scoped);
- a non-root module uses `exclude_module` → error;
- `exclude_module` names an unknown module → error that lists the known modules.

`tests/extension_errors_test.sh` passes, and so do `bazel test //cc/...` and `tests/run_examples.sh library_module`, `multi_toolchain`.

**Note:** this is the decision the developer made, scoped names plus root exclusion. The exact syntax may change during H1's `/plan-red` if `bazel_cc_hermetic`'s architecture shows a better seam. E2 must then follow H1's final interface.

### H2 — `bazel_cc_hermetic`: remove `examples/esp_idf`  ·  Infra  ·  after E1 merges

**Delivers:** This repo no longer contains the ESP-IDF example. The docs point to `bazel-esp-idf`.

**Files:**
- delete `examples/esp_idf/`;
- `.github/workflows/ci-macos.yml` (remove `esp_idf` from the `linux_only` list, line 63, and from the comments at lines 8 and 60);
- `docs/features/toolchains.md` (the ESP-IDF bullet becomes one pointer);
- `docs/architecture.md:300` (remove `esp_idf` from the list);
- delete `docs/deferred-answers/2026-11-28-esp-idf-generation-idf5-vs-idf6.md` and `docs/deferred-answers/2026-11-28-esp-gcc15-dynconfig-gcc-exec-prefix.md` (they moved).

History entries stay. The doc edits go through `docs/1-WIP/`.

**Proof (V2):** `bazel test //...` in the root. `tests/run_examples.sh multi_toolchain` (keeps xtensa coverage). `git grep -n esp_idf` shows only history entries and the pointer.

---

### E1 — bootstrap `bazel-esp-idf` with the moved example  ·  Infra  ·  wave 1

**Delivers:** The new repo, with the moved history and the existing example building green in CI. The example is unchanged: IDF 5.5, esp32-libs 3.3.13, gcc 14.4.

**Steps that the changeset expands:**
1. `git filter-repo` on a clone of `bazel_cc_hermetic`. Keep these paths: `examples/esp_idf/`, `docs/changelog/2026-11-28-bzlmod-n8-esp-idf-example.md`, `docs/changesets/2026-11-28-bzlmod-n8-esp-idf-example.md`, and the 2 deferred answers. Move `examples/esp_idf/` → `examples/esp_idf_legacy/`.
2. Push that history as `main` of the empty repo. This is the base commit and has no PR. Then branch E1 from it.
3. Root files:
   - `MODULE.bazel`: module `bazel_esp_idf`, version `0.0.0`.
   - `.bazelversion` `9.3.3`.
   - `.bazelrc` with `--repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`.
   - `.bazelignore` (`examples/`).
   - `README.md`.
   - `AGENTS.md`, `CLAUDE.md` (`@AGENTS.md`), and `.agents/` installed from `mantasindrasius/skills` the same way as in `bazel_cc_hermetic` (#52).
   - The docs layout from `bazel_cc_hermetic` `AGENTS.md` § Docs layout.
   - The design and this plan under `docs/superpowers/`.
4. In the example's `MODULE.bazel`, replace `local_path_override` with `git_override(module_name = "bazel_cc_hermetic", remote = "https://github.com/mantasindrasius/bazel-cc-hermetic.git", commit = "<current main>")`. The checks still come from `@bazel_cc_hermetic//tests/checks`.
5. CI: `.github/workflows/ci.yml` (Linux x86_64: root `bazel test //...` + every `examples/*`), `forcebuild.yml`, `docs-wip-wrap-check.yml` and `scripts/check-unwrapped-wip.sh`, copied from `bazel_cc_hermetic` and adapted. Also `tests/run_examples.sh`.

**Proof (V2):** `tests/run_examples.sh esp_idf_legacy` passes. These are the same 3 tests that passed in `bazel_cc_hermetic` (`app_elf_machine_test`, `app_symbols_test`, `app_entry_test`). CI `ci.yml` is green on the PR.

### E2 — chip toolchains, host toolchains, Python  ·  Feature  ·  wave 2

**Needs:** H1 merged (repin `git_override` to that commit).

**Delivers:** A consumer that adds `bazel_dep(name = "bazel_esp_idf")` gets the chip toolchains and the hermetic Python with no `cc` tags of its own.

**Files:**
- `esp_idf/chips.bzl`: `CHIPS` dict. The key is the chip name. The value is a struct with these fields:
  - `arch` (`"xtensa"` or `"riscv32"`)
  - `gcc` (archive name)
  - `tool_prefix` (`"xtensa-esp32-elf-"`, or `"riscv32-esp-elf-"` for c3/c6/h2)
  - `cpu_constraint` (`@platforms//cpu:xtensa` or `@platforms//cpu:riscv32`)
  - `qemu_machine` (`"esp32"`, `"esp32c3"` or `None`)
  - `libs_package` (`"esp32-libs"`, …)
  - `bootloader_offset` (`0x1000` for esp32, `0x0` for c3/c6/h2)
- `MODULE.bazel`: `cc` tags for the gcc archives (2 arches × 3 hosts), one `cc.target` for each chip (`freestanding = True`, constraints cpu + `@platforms//os:none`, chip `tool_prefix`), and zig 0.17.1 host targets (`linux_x86_64`, `linux_aarch64`, `macos_aarch64`). Also `rules_python` with `pip.parse(hub_name = "idf_pip", …)` for each host, and `rules_foreign_cc` with the tools tags from Global Constraints.
- `esp_idf/platforms/BUILD.bazel`: one `platform` for each chip, named `//esp_idf/platforms:<chip>`.
- `esp_idf/python/requirements.in`, `constraints.txt`, `requirements_lock_{linux_x86_64,linux_aarch64,macos_aarch64}.txt`, and `update_locks.sh` (runs `uv pip compile --generate-hashes --only-binary :all: --no-binary esptool` for each host).
- `esp_idf/private/idf_python.py` + `py_binary` `//esp_idf/private:idf_python`. It accepts `script.py args`, `-m mod args` and `-c code`, and skips the `-u`, `-B`, `-E` and `-s` flags.

**Interfaces (produces):** `CHIPS`, `//esp_idf/platforms:<chip>`, `//esp_idf/private:idf_python`, and the consumer-visible fact that no `cc` tags are needed.

**Proof (V1, fail→pass):**
- `examples/toolchains/`: a `cc_binary` for each chip through `platform_binary`. The ELF-machine checks expect 94 for esp32 and 243 for c3/c6/h2.
- An `sh_test`, `idf_python_test`: `idf_python -m esptool version` prints `v5.7.0`; `idf_python -c "import kconfgen"` exits 0; and `idf_python <script>` passes argv.
- A lock test: `update_locks.sh --check` gives no diff.

**Open question for this node's red step:** does `tools.explicit()` from the non-root `bazel_esp_idf` reach the consumer? Test it in `examples/toolchains`. If it does not, the consumer `MODULE.bazel` repeats the tags, `README.md` documents them, and a check in the E3 rule fails with a message that names the missing tags when it finds the host-PATH cmake toolchain.

### E3 — source path: `esp_idf_firmware` for esp32 via rules_foreign_cc  ·  Feature  ·  wave 3

**Delivers:** `esp_idf_firmware(name, chip, srcs, sdkconfig, …)` with `sdkconfig` set builds the real IDF project and returns `EspIdfFirmwareInfo`.

**Files:**
- `esp_idf/defs.bzl`: public `esp_idf_firmware` macro.
- `esp_idf/private/providers.bzl`: `EspIdfFirmwareInfo` with fields `chip: str`, `elf: File`, `app_bin: File`, `bootloader_bin: File`, `partition_table_bin: File`, `flash_args: dict[int offset → File]`.
- `esp_idf/private/toolchain_bundle.bzl`: rule `esp_idf_toolchain_bundle(chip)`. It uses an outgoing transition to `//esp_idf/platforms:<chip>`, resolves `@bazel_tools//tools/cpp:toolchain_type`, and returns `DefaultInfo(files = all_files)` plus `EspIdfToolchainBundleInfo(bin_dir: str)`, where `bin_dir` is the exec-root-relative path of the compiler's directory.
- `esp_idf/private/project.bzl`: rule `esp_idf_project_tree`. It makes the CMake project directory (a TreeArtifact) with the top-level `CMakeLists.txt` (`include($ENV{IDF_PATH}/tools/cmake/project.cmake)`, `project(<name>)`), `main/` with the `srcs` and a generated `idf_component_register`, and `sdkconfig.defaults`. It always adds `CONFIG_APP_REPRODUCIBLE_BUILD=y` and `CONFIG_IDF_TARGET="<chip>"` to `sdkconfig.defaults`.
- `esp_idf/private/source_build.bzl`: wraps `rules_foreign_cc` `cmake()` with these settings:
  - `generate_crosstool_file = False`; generator Ninja; `install = False`.
  - Cache entries: `IDF_TARGET`, `PYTHON` (idf_python), `PYTHON_DEPS_CHECKED=1`. Cleared: `CMAKE_AR`, `CMAKE_RANLIB`, `CMAKE_{C,CXX,ASM}_FLAGS`, `CMAKE_{EXE,SHARED,MODULE}_LINKER_FLAGS`.
  - Env: `IDF_PATH`, `IDF_COMPONENT_MANAGER=0`, `IDF_SKIP_CHECK_SUBMODULES=1`, the explicit `IDF_VER` (`v6.1.1`), and a `PATH` of ninja dir + bundle `bin_dir` + `/usr/bin:/bin` **with git hidden**. The changeset decides the mechanism, for example a `git` shim dir first on `PATH` that exits 1.
  - A postfix script copies `<name>.elf`, `<name>.bin`, `bootloader/bootloader.bin`, `partition_table/partition-table.bin` and `flasher_args.json`.
  - A small rule after it turns the outputs into `EspIdfFirmwareInfo`. It reads `flasher_args.json` with a Python action into a `flash_args.json` with integer offsets.
- `esp_idf/extensions.bzl`: extension `esp_idf`, which creates repo `esp_idf_src` (the v6.1.1 zip). `BUILD`: `filegroup(name = "all", …)` that excludes `.git`, `docs`, `examples` and `**/test_apps`.
- `examples/hello_esp32/`: `main/hello.c` (prints `Hello from bazel_esp_idf` with `ESP_LOGI(TAG, …)`) and `sdkconfig.defaults`. Target `:hello_esp32_src`.

**Interfaces (produces):** `esp_idf_firmware` (source path), `EspIdfFirmwareInfo`, `esp_idf_toolchain_bundle`, `@esp_idf_src//:all`.

**Proof (V1, fail→pass):**
- `hello_esp32_src` builds.
- `elf_machine` = 94.
- `tests/checks/esp_image.sh <app_bin> esp32` (copy it from `bazel_cc_hermetic/tests/checks/esp_image.sh`) passes.
- The partition table has 3 entries, read with `gen_esp32part` through `idf_python`.
- `flash_args` has the keys `0x1000`, `0x8000` and `0x10000`.
- `strings` on the ELF finds no `/home/`, no `/Users/` and no sandbox path.
- Review Focus 1: an analysis or build failure test for an sdkconfig that names `esp32c3` for `chip = "esp32"`.
- Review Focus 3 and 4: CI steps in `ci.yml`.

### E4 — QEMU from source + `esp_idf_qemu_test`  ·  Feature  ·  wave 4

**Starts with a spike.** Build Espressif QEMU `esp-develop-9.2.2-20260417` with `rules_foreign_cc` on the zig host toolchain, with `--target-list=xtensa-softmmu,riscv32-softmmu` and SDL, audio, slirp, gtk, vnc and opengl turned off. Use glib, pixman and zlib from pinned sources (meson wraps with hashes, or BCR modules). Check libgcrypt: if the esp32 machine needs it, build it too. Do this on Linux x86_64 and macOS arm64 (with `#forcebuild`). **If a dependency cannot be built hermetically, halt the row ⛔ and ask the developer. Do not use host libraries.**

**Files:** `esp_idf/qemu/` (repo rules + BUILD for QEMU and its deps), `esp_idf/private/qemu_test.bzl`, and `esp_idf/private/qemu_runner.py`.

**Interfaces (produces):**
- `esp_idf_qemu_test(name, firmware, expect: list[str], timeout_s: int = 30)`. It merges the flash image with `esptool merge-bin --fill-flash-size 4MB`, runs `qemu-system-<arch> -nographic -machine <qemu_machine> -drive file=…,if=mtd,format=raw -nic none`, and passes when every `expect` string appears on the UART, in order, before the timeout.
- It fails at analysis for a chip with `qemu_machine = None`.

**Proof (V1):** `examples/hello_esp32:boot_test` passes with `expect = ["ESP-IDF v6.1.1 2nd stage bootloader", "Calling app_main()", "Hello from bazel_esp_idf"]`. A negative test proves that an `expect` that never appears fails within the timeout and prints the UART log.

### E8 — `bazel run` flash and monitor  ·  Feature  ·  wave 4

**Files:** `esp_idf/private/flash.bzl`. The macro adds `<name>.flash` and `<name>.monitor` to `esp_idf_firmware`.

**Interfaces:**
- `<name>.flash` runs `idf_python -m esptool --chip <chip> write-flash` with `flash_args`, and passes extra args through (`bazel run :app.flash -- -p /dev/ttyUSB0`).
- `<name>.monitor` runs `idf_python -m esp_idf_monitor --toolchain-prefix <bundle bin>/<tool_prefix> <elf>`.

**Proof (V1):** An `sh_test` runs the `.flash` launcher with `--dry-run`, a flag that the launcher itself adds. With it, the launcher prints the esptool command and does not run it. The test checks that the command has the right offsets and files. The monitor launcher is tested with `--help` (exit 0). There is no hardware in CI. The real-device check is a V4 procedure, and it needs the developer's consent at planning time.

### E6 — prebuilt path + migrate the legacy example  ·  Feature  ·  wave 5

**Delivers:** `esp_idf_firmware` without `sdkconfig` links natively against `<chip>-libs-4.0.0`. `examples/esp_idf_legacy` becomes `examples/hello_esp32` prebuilt target `:hello_esp32_pre`.

**Files:**
- `esp_idf/extensions.bzl`: repos `esp_idf_libs_<chip>` for each chip.
- `esp_idf/private/libs.BUILD.tpl`: generated from the package's `flags/*` by a repo rule, `esp_idf/private/libs_repo.bzl`, and **not** hand-written like the old `idf.BUILD`. It gives the targets `:idf` (`cc_library`), `:ld_scripts`, `:bootloader_bin` and `:sdkconfig`, and the chip copts.
- `esp_idf/private/prebuilt_build.bzl`: a `cc_binary` (through `platform_binary` to the chip's platform), `gen_esp32part` and `esptool elf2image` actions → `EspIdfFirmwareInfo`. It uses the default IDF partition table unless `partitions` is set (E7).
- Delete `examples/esp_idf_legacy/`. Its history stays in git.

**Proof (V1):**
- `hello_esp32_pre` builds, has `elf_machine` 94, and passes `esp_image.sh`.
- `boot_test_pre` expects the same lines as E4.
- A symbol test expects `app_main`, `call_start_cpu0` and `esp_log` (IDF 6 API, as described in the moved deferred answer).

### E5 — esp32c3 (riscv) on the source path + QEMU  ·  Feature  ·  wave 5

**Files:** `examples/hello_esp32c3/` (same shape as `hello_esp32`); `CHIPS["esp32c3"]` is already there from E2.

**Proof (V1):**
- `hello_esp32c3_src` builds; `elf_machine` = 243; `esp_image.sh <bin> esp32c3`.
- `boot_test` expects the same lines, through `qemu-system-riscv32 -machine esp32c3`.
- Review Focus 2: one `bazel build //...` in the examples builds both chips.
- After E6 is in, also `hello_esp32c3_pre`: it builds and boots.

### E7 — `esp_idf_component`, managed components, partitions  ·  Feature  ·  wave 6

**Files:**
- `esp_idf/defs.bzl`: `esp_idf_component`.
- `esp_idf/private/component.bzl`: provider `EspIdfComponentInfo(name, srcs, hdrs, includes, requires, priv_requires, deps)`. On the prebuilt path it gives a `cc_library`. On the source path `esp_idf_project_tree` puts it under `components/<name>/` with a generated `CMakeLists.txt`.
- `esp_idf/extensions.bzl`: tag `esp_idf.components(manifest, lock)`. It reads `dependencies.lock` and creates one repo for each component from the registry URL in the lock, with the lock's hash. Hub `@idf_components`.
- `esp_idf/private/update_components.sh`: a `bazel run` target that runs the hermetic `idf_component_manager` to refresh `dependencies.lock`.
- `partitions` attribute: `gen_esp32part` on both paths. On the source path, `CONFIG_PARTITION_TABLE_CUSTOM=y` and `CONFIG_PARTITION_TABLE_CUSTOM_FILENAME`.

**Proof (V1):** `examples/components/`:
- A local component that `requires = ["driver"]` builds on both paths.
- A managed component, `espressif/led_strip`, pinned in the lock, builds on the source path.
- A custom `partitions.csv` with a 2 MB factory app is decoded and checked.
- Boot test on esp32.
- Review Focus 5: a firmware without `sdkconfig` and with `managed_components` fails at analysis with a message that contains `add an sdkconfig`.

### E9 — esp32c6 / esp32h2 + Zigbee  ·  Feature  ·  wave 7

**Files:** `examples/zigbee_ed_esp32c6/` (prebuilt path, a ZED app based on the IDF/esp-zigbee light-bulb example, ported) and `examples/zigbee_zc_esp32h2/` (source path, project `sdkconfig` with `CONFIG_ZB_ENABLED=y`, `CONFIG_ZB_ZCZR=y`, and managed components `espressif/esp-zigbee-lib` and `espressif/esp-zboss-lib` pinned in the lock).

**Proof (V1, build-only):**
- `elf_machine` 243 and `esp_image.sh` for each chip.
- A symbol test expects `esp_zb_init` in both ELFs.
- `esp_idf_qemu_test` on these chips fails at analysis (negative test from E4, here on real chips).

### E10 — `idf.py` parity, 3-host matrix, hermeticity  ·  Infra  ·  wave 8

**Files:**
- `.github/workflows/ci.yml`: matrix `ubuntu-latest`, `ubuntu-24.04-arm`, `macos-latest`.
- `.github/workflows/parity.yml`: a job in container `espressif/idf:v6.1.1`. It runs `idf.py -C examples/hello_esp32 build` with the same `sdkconfig.defaults` (plus the forced `CONFIG_APP_REPRODUCIBLE_BUILD=y`) and compares the result with the Bazel artifacts that the Linux job uploads.
- `scripts/compare_parity.sh`: the comparison.

**Proof (V3):** The parity job records, for each `.bin`, the sha256 from both sides. The goal is byte-identical output. If it is not identical, `compare_parity.sh` compares the ELF section sizes and the global symbol set, and the changeset records the reason for the difference. All examples pass on all 3 runners.

---

## Self-review notes

- Spec coverage:
  - G1 → E3, E6, E7. G2 → E3 and E6. G3 → E3, E5, E9.
  - G4 → E3 and E6. G5 → E2, E3, E4.
  - G6 → E2. G7 → E8. G8 → E7. G9 → E7. G10 → E9.
  - G11 → E10 (and E4's macOS spike). G12 → E4, E5, E10.
  - §11 → E1 and H2. §7.1 prerequisite → H1.
- The types match between nodes: `EspIdfFirmwareInfo` (E3) is used by E4, E6, E7 and E8. `CHIPS` (E2) is used by E3–E9. `esp_idf_toolchain_bundle` (E3) is used by E8.
