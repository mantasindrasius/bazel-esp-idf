# bazel_esp_idf — design

Date: 2026-12-19 · Status: for approval · Repo: `git@github.com:mantasindrasius/bazel-esp-idf.git`
(empty; the developer makes it **public** before CI is set up, like the other two repos) · Reference: `wix-a/makers-lt`, package `maker-build/maker-esp-idf`

## 1. Intent

Move the ESP-IDF support out of `bazel_cc_hermetic` into its own module, `bazel_esp_idf`, and grow
it from one example into **Bazel rules that build real ESP-IDF firmware**. This is the same
split that `bazel_arduino_framework` did in bazel_cc_hermetic#51. `bazel_cc_hermetic` keeps
only the C/C++ toolchains, and `bazel_esp_idf` uses them.

The reference (`@wix/maker-esp-idf`) wraps `idf.py`. It installs ESP-IDF with `install.sh`, uses
the host Python, pip and git, and lets ESP-IDF's CMake build. It has the API
`espIdfProject({target, srcs, components, deps})` and
`espIdfComponent({componentName, srcs, includeDirs, requires})`. It also installs SDKs (Zigbee,
Matter, RainMaker, ADF) automatically. `bazel_esp_idf` gives the same capabilities in Bazel,
**hermetically**.

## 2. Goals

- G1. IDF-shaped Starlark rules: `esp_idf_component` and `esp_idf_firmware` (§6).
- G2. **ESP-IDF v6.1.1.**
- G3. Chips: **esp32** (xtensa) and **esp32c3** (riscv) build and boot in QEMU. **esp32c6** and
  **esp32h2** build only, because QEMU has no machine for them.
- G4. **Pre-download what is available, compile the rest.** Two build paths share one API (§5).
- G5. Every tool is hermetic and pinned with `sha256`/`integrity`: gcc, cmake, ninja, Python and
  its wheels, esptool, QEMU and the IDF source. The host compiler, host Python and host libraries
  are never used.
- G6. Python comes from `rules_python` (approved new dependency). It uses a hashed lock file for
  Linux x86_64, Linux arm64 and macOS arm64. **Binary wheels only**, except pure-Python sdists
  (today only `esptool`, checked on all 3 hosts). A lock that needs a compiled sdist fails. *(Call
  made by the designer.)*
- G7. `bazel run` targets for flash and monitor, through the hermetic esptool and
  esp-idf-monitor.
- G8. IDF Component Manager dependencies (`idf_component.yml`) are pinned by a module extension.
  A build action never downloads.
- G9. A custom partition table (`partitions.csv` → `gen_esp32part`).
- G10. The ESP Zigbee SDK on esp32c6 and esp32h2. v1 examples: an **end device on the prebuilt
  path** (esp32c6; `esp32c6-libs-4.0.0` ships `CONFIG_ZB_ENABLED=y`, `CONFIG_ZB_ZED=y` and the
  `esp-zigbee` libs) and a **coordinator on the source path** (esp32h2, project sdkconfig).
- G11. Host platforms: **Linux x86_64, Linux arm64, macOS arm64**, for local builds and in CI.
- G12. PR checks prove real ESP-IDF (§9): the firmware boots in QEMU, ESP-IDF compiles from
  source, and the output is the same as `idf.py`.

## 3. Non-goals

- Matter, RainMaker and ADF SDKs (not in v1; the SDK mechanism of G10 must let them be added later).
- Other ESP-IDF versions (one version, v6.1.1; the version is data, so a later bump is a pin change).
- s2, s3, c5, p4 chips (the chip table must let them be added as data).
- Windows hosts.
- Per-component Bazel compile actions for ESP-IDF's own components (rejected approach, §4).
- Clang (`IDF_TOOLCHAIN=clang`).

## 4. Approaches considered

| | Approach | Trade-off | Decision |
|---|---|---|---|
| A | A repo rule runs only CMake configure, reads `project_description.json` and writes one `cc_library` for each IDF component | Incremental and cached per component, but a lot of code to keep `idf.py` semantics (ldgen, kconfig, link order) | Rejected |
| B | Checked-in generated BUILD files for each chip and the default config | Cannot follow a project `sdkconfig` | Rejected |
| C | **`rules_foreign_cc` `cmake()` runs the real ESP-IDF build as one action** | Real `idf.py` semantics, least code. One opaque action (about 60 s cold), no per-file incremental build | **Picked by the developer** |

Inside C, the developer also chose:
- **Two paths** for the prebuilt libraries (§5).
- **Host configuration plus toolchain bundle** for the CMake action (§7.1). `rules_foreign_cc` does
  not patch.
- **QEMU built from source** (§8).

## 5. Two build paths, one API

| | Prebuilt path | Source path |
|---|---|---|
| When | `esp_idf_firmware` has **no** `sdkconfig` attribute | `esp_idf_firmware` has a project `sdkconfig` (defaults file) |
| ESP-IDF | arduino-esp32 **4.0.0** `<chip>-libs-4.0.0.zip` (built from ESP-IDF v6.1.1): headers, `lib/*.a`, linker scripts, `flags/*`, sdkconfig | `esp-idf-v6.1.1.zip` release archive (sha256 `07572e75dd4ea96aea493af1614f3314ea90c5e205259b485d2c809e8d45986d`, submodules included) |
| Build | Native Bazel: the app and the user components are `cc_library`/`cc_binary` on the `bazel_cc_hermetic` chip toolchain, linked against the prebuilt libs (the method of the current `examples/esp_idf`) | `rules_foreign_cc` `cmake()` runs ESP-IDF's CMake project (§7) |
| Bootloader, partition table, image | Bootloader from the libs package; `gen_esp32part`; `esptool elf2image` as Bazel actions | Produced by the IDF build |
| Speed | Fast, incremental | About 60 s cold for `hello_world`, one action |

Both paths give the same outputs through one provider, `EspIdfFirmwareInfo`: `elf`, `app_bin`,
`bootloader_bin`, `partition_table_bin`, `flash_args` (offset → file) and `chip`. Flash, QEMU and
parity targets use only this provider.

A user component (`esp_idf_component`) works on both paths. On the prebuilt path it is a
`cc_library`. On the source path its files are put into the CMake project tree with a generated
`CMakeLists.txt` that calls `idf_component_register(SRCS … INCLUDE_DIRS … REQUIRES … PRIV_REQUIRES …)`.

## 6. Public API (sketch — the builder may refine attribute names)

```starlark
load("@bazel_esp_idf//esp_idf:defs.bzl", "esp_idf_component", "esp_idf_firmware")

esp_idf_component(
    name = "blink_led",
    srcs = ["blink_led.c"],
    hdrs = ["include/blink_led.h"],
    includes = ["include"],
    requires = ["driver"],          # IDF component names, public
    priv_requires = ["esp_timer"],
    deps = [":other_component"],    # other esp_idf_component targets
)

esp_idf_firmware(
    name = "app",
    chip = "esp32c3",               # esp32 | esp32c3 | esp32c6 | esp32h2
    srcs = ["main/app_main.c"],     # the "main" component
    components = [":blink_led"],
    sdkconfig = "sdkconfig.defaults",   # optional: present → source path
    partitions = "partitions.csv",      # optional
    managed_components = ["@idf_components//espressif__led_strip"],  # from the extension
)
# Generated: :app (EspIdfFirmwareInfo, DefaultInfo = .bin files), :app.elf, :app.flash (bazel run),
#            :app.monitor (bazel run), :app.qemu (bazel run, esp32/esp32c3 only)
```

Module extension (in the consumer's `MODULE.bazel`):

```starlark
esp_idf = use_extension("@bazel_esp_idf//esp_idf:extensions.bzl", "esp_idf")
esp_idf.components(manifest = "//main:idf_component.yml", lock = "//:dependencies.lock")
use_repo(esp_idf, "idf_components")
```

Managed components work **on the source path only**. If a firmware without `sdkconfig` names
`managed_components`, the build fails with an error that says to add an `sdkconfig`. The prebuilt
path has no CMake-to-Bazel translator.

`dependencies.lock` is the file the IDF Component Manager writes. The extension downloads each
locked component from the registry with its recorded hash, and does not resolve versions itself.
How users refresh the lock (a `bazel run` target that runs the hermetic component manager) is the
builder's call.

## 7. Source path internals (proven by the spike)

The spike built `examples/get-started/hello_world` for esp32 and booted it in QEMU (see §12).
The rule must keep these facts:

### 7.1 Where the action runs and which compiler it uses
- `rules_foreign_cc` 0.17.0 fails for an xtensa or riscv32 target platform ("target_arch is
  unknown"). The `cmake()` action therefore runs in the **host configuration**.
- A small rule, `esp_idf_toolchain_bundle`, transitions to the chip's platform and resolves the
  `bazel_cc_hermetic` C++ toolchain. It gives the compiler files and the `bin/` directory to the
  action. The action puts that `bin/` on `PATH`, and IDF's own `toolchain-<chip>.cmake` then
  selects `xtensa-esp32-elf-gcc` (or `riscv32-esp-elf-gcc`) by name. The design uses no
  `external/<repo>` path: every path comes from a `Label` or a provider.
- `generate_crosstool_file = False`. The cache entries `CMAKE_AR`, `CMAKE_RANLIB`, `CMAKE_*_FLAGS`
  and `CMAKE_*_LINKER_FLAGS` are cleared, because `rules_foreign_cc` fills them from the host
  toolchain (zig `-target x86_64-linux-gnu…`), and that breaks the xtensa compiler.
- **Who declares the toolchains (prerequisite).** Today `bazel_cc_hermetic` accepts `cc` tags
  only from the root module (`cc/extensions.bzl:267-272`). A **first PR in `bazel_cc_hermetic`**
  lets non-root modules declare `cc.archive`/`cc.compiler`/`cc.target`. Names are scoped to the
  declaring module, so two modules cannot collide. The root module still decides what is
  registered. `bazel_esp_idf` then declares the chip gcc toolchains and the zig host toolchains
  itself, and a consumer writes only `esp_idf` tags. The builder of that PR decides how the root
  turns off or overrides a library module's toolchains (for example, a consumer that has its own
  host toolchain), and documents it.
- The cross compilers are the versions that IDF v6.1.1 `tools/tools.json` recommends:
  `esp-15.2.0_20251204` xtensa and riscv32 gcc, for the 3 hosts. They are declared as
  `bazel_cc_hermetic` `cc.archive`/`cc.compiler`/`cc.target`, with
  `env = {"GCC_EXEC_PREFIX": "{archive_root}/lib/gcc/"}` (dynconfig compilers).

### 7.2 rules_foreign_cc must be made hermetic
The defaults of `rules_foreign_cc` register a host-PATH cmake and compile a ninja wrapper with
the host C++ compiler. The module sets:
```starlark
tools = use_extension("@rules_foreign_cc//foreign_cc:extensions.bzl", "tools")
tools.explicit()
tools.cmake(mode = "binary", version = "4.0.7")
tools.ninja(mode = "binary", version = "1.12.1")
tools.make(mode = "noop")
tools.m4(mode = "noop")
tools.pkgconfig(mode = "noop")
```
It also declares hermetic **host** `cc.target`s (zig, as in `bazel_cc_hermetic/examples/zig`) for
linux-x86_64, linux-aarch64 and macos-aarch64 (possible after the prerequisite PR in §7.1). The ninja wrapper and the QEMU build (§8) compile
with them. **Open:** a `tools.explicit()` in a non-root module may not reach the consumer's root.
If the consumer must repeat these tags, the builder documents that and adds a check that fails
clearly.

### 7.3 Python
- `rules_python` 2.5.x, Python 3.12, `pip.parse` hub `idf_pip`. The lock is generated with
  `uv pip compile --generate-hashes` from IDF's `tools/requirements/requirements.core.txt` and
  the Espressif constraints file `espidf.constraints.v6.1.txt` (lines that start with `--` are
  removed). There is one lock for each host platform. In the spike, the lock had 62 packages.
- `idf_python`: a `py_binary` launcher that acts as an interpreter. It supports
  `script.py args`, `-m module args` and `-c code`, and its deps are all of `idf_pip`. CMake gets
  it as `-DPYTHON=…`, with `-DPYTHON_DEPS_CHECKED=1` (this turns off IDF's dependency check, which
  needs a venv).

### 7.4 Environment of the action
- `IDF_PATH` is the IDF source repo, as a `Label`.
- `IDF_COMPONENT_MANAGER=0`: managed components come pre-fetched (§6) and go into the project as
  local components.
- `IDF_SKIP_CHECK_SUBMODULES=1`.
- `PATH` is the ninja binary, the toolchain bundle `bin/`, and the minimum host directories that
  `rules_foreign_cc`'s bash scripts need. The bootloader is an IDF ExternalProject, and it finds
  `ninja` only through `PATH`.
- **No host git.** In the spike, IDF found `/usr/bin/git`. The rule must give a `PATH` without
  git and set the IDF version explicitly (`IDF_VER`/`version.txt`), so that the output does not
  depend on the host.
- `CONFIG_APP_REPRODUCIBLE_BUILD=y` is forced into the effective sdkconfig. This makes the
  outputs reproducible and lets the parity check compare them (§9).

### 7.5 Outputs
`install = False`. A `postfix_script` copies `<name>.elf`, `<name>.bin`, `bootloader/bootloader.bin`,
`partition_table/partition-table.bin` and `flasher_args.json` into the install directory. The rule
reads `flasher_args.json` to make `flash_args`.

## 8. QEMU

- Espressif's QEMU fork, tag `esp-develop-9.2.2-20260417` (the version IDF v6.1.1 recommends), is
  **built from source** with `rules_foreign_cc` (meson, or configure plus ninja). It uses the
  hermetic host toolchain, and `--target-list=xtensa-softmmu,riscv32-softmmu` with **no SDL, no
  audio, no slirp** (the test needs only `-nographic` and the UART).
- **Reason:** the prebuilt QEMU loads 14+ host shared libraries (SDL2, slirp, pulseaudio,
  sndfile, FLAC, vorbis, …). The spike needed all of them to start it.
- **Risk:** QEMU needs glib, and pixman and zlib. They must also come hermetically, through meson
  subprojects/wraps pinned with hashes or as BCR modules. Espressif's esp32 machine may need
  libgcrypt. **The first task of the QEMU work is a spike that proves this on Linux x86_64 and
  macOS arm64.** If a dependency cannot be built hermetically, the builder stops and asks. The
  builder must not switch to host libraries.
- The test rule `esp_idf_qemu_test(firmware, expect = [...], timeout)`:
  1. `esptool merge-bin --fill-flash-size 4MB` (the hermetic esptool) makes the flash image.
  2. `qemu-system-{xtensa,riscv32} -nographic -machine <chip> -drive file=…,if=mtd,format=raw -nic none` boots it.
  3. The test reads the UART and passes when every `expect` line appears in order before the timeout.

## 9. CI and PR checks

GitHub Actions on `ubuntu-latest` (x86_64), `ubuntu-24.04-arm` and `macos-latest` (arm64).
Every runner runs `bazel test //...` in the root module and in every `examples/*`.

| Check | Proves | Runners |
|---|---|---|
| QEMU boot | `examples/hello_esp32` and `examples/hello_esp32c3` boot on both paths. The tests expect `Calling app_main()` and the app's own `ESP_LOGI` line | all 3 |
| Source build | The source-path examples compile ESP-IDF from the v6.1.1 source archive | all 3 |
| Build-only chips | esp32c6 and esp32h2 Zigbee examples build (ELF machine, image header, partition table checks) | all 3 |
| `idf.py` parity | A separate job in `espressif/idf:v6.1.1` runs `idf.py build` on the same source-path project and the same `sdkconfig.defaults`. The job compares `partition-table.bin`, `bootloader.bin` and the app `.bin` with the Bazel outputs. The goal is byte-identical output (reproducible build, same gcc version). If paths or the build environment make that impossible, the builder compares ELF section sizes and the symbol set, and records the reason | Linux x86_64 |
| Hermeticity | Builds run with `--repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`. A check proves that `strings` of the outputs contain no host path | Linux x86_64 |

The workflow conventions follow `bazel_cc_hermetic`: build checks run on ready PRs and `main`, and
`#forcebuild` works on drafts. The repo gets the same `.agents` skills and `AGENTS.md` shape as
`bazel_cc_hermetic` and `bazel_arduino_framework`.

## 10. Repo layout (proposal)

```
MODULE.bazel             bazel_dep bazel_cc_hermetic (git_override, pinned commit), rules_foreign_cc,
                         rules_python, platforms, rules_cc, bazel_skylib
esp_idf/
  defs.bzl               public rules
  extensions.bzl         esp_idf extension: IDF source, *-libs, gcc, QEMU source, managed components
  chips.bzl              chip table: arch, gcc, QEMU machine, libs package, flash offsets
  private/               rule implementations, idf_python launcher, cmake project assembly
  python/requirements_*  locks, one per host
examples/                hello_esp32, hello_esp32c3 (both paths), zigbee_esp32c6, zigbee_esp32h2,
                         components (managed + local components), partitions
docs/                    same layout as bazel_cc_hermetic (features/, architecture.md, 1-WIP/, …)
```

The chip table is data: adding s3 or another IDF version is a table and pin change, not new code.

## 11. The move out of bazel_cc_hermetic

0. **Prerequisite PR in bazel_cc_hermetic**: `cc` tags from non-root modules (§7.1).
1. **New repo bootstrap.** `git filter-repo` carries the history of `examples/esp_idf` and of its
   records (the n8 changelog and changeset entries, and the deferred answers
   `2026-11-28-esp-idf-generation-idf5-vs-idf6.md` and
   `2026-11-28-esp-gcc15-dynconfig-gcc-exec-prefix.md`). `bazel_cc_hermetic` comes in through
   `bazel_dep` + `git_override` at the `main` commit that contains step 0.
2. The old example becomes the first prebuilt-path example. It moves from ESP-IDF 5.5
   (`esp32-libs-3.3.13`, gcc 14.4) to v6.1.1 (`esp32-libs-4.0.0`, gcc 15.2), with tests that
   change to the IDF 6 log API (`esp_log`, not `esp_log_write`), as the deferred answer described.
3. **bazel_cc_hermetic PR** (after the new repo's first PR is green): remove `examples/esp_idf`,
   remove it from the Linux-only list in `ci-macos.yml`, and change `docs/features/toolchains.md`
   and `docs/architecture.md` to point to the new repo. Delete the moved deferred-answer records.
   History entries stay (they are terminal). `tests/checks/` stays shared. This repo keeps its
   xtensa toolchain coverage through `multi_toolchain`.

## 12. Spike evidence (2026-12-19, throwaway, Linux x86_64)

- `rules_foreign_cc` 0.17.0 + `rules_python` 2.5.2 + `bazel_cc_hermetic` (local) + IDF v6.1.1
  zip + xtensa gcc `esp-15.2.0_20251204` → `hello_world.elf/.bin`, `bootloader.bin`,
  `partition-table.bin`. Cold action about 60 s.
- QEMU `esp_develop_9.2.2_20260417` (prebuilt + extracted Ubuntu libs, spike only) booted it:
  `ESP-IDF v6.1.1 2nd stage bootloader` … `Calling app_main()` … `Hello world!`.

## 13. Left to the builder

- Exact attribute names, provider fields, and the file layout under `esp_idf/private/`.
- How `esp_idf_component` makes the CMake component tree (a generated directory, or symlinks).
- The lock-refresh command for managed components and for the Python locks.
- The order of the work and how it is split into PRs (a stack is expected).
- The fallback rule for the parity comparison (§9), within the stated goal.
