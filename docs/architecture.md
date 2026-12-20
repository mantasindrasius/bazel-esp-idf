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
  qemu/                   the hermetic QEMU build: sources.bzl (the pins), build.bzl (the
                          build rules), the machines test
  private/idf_python.py   the hermetic IDF Python launcher (py_binary //esp_idf/private:idf_python)
  private/flash.bzl       esp_idf_flash and esp_idf_monitor — the `bazel run` flash/monitor targets
  private/component.bzl   esp_idf_component — a local component both build paths use
  private/components_lock.bzl   the dependencies.lock parser (a pure function)
  private/update_components.sh  the `bazel run` lock refresh (the one registry-reaching command)
  private/qemu_test.bzl   the esp_idf_qemu_test rule (exported from esp_idf/defs.bzl)
  private/qemu_runner.py  the boot-test runner: merge-bin, QEMU boot, ordered UART expects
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
through `//esp_idf/private:idf_python`, a launcher over the hermetic interpreter. In script mode
(`idf_python <script.py>`) the launcher prepends the script's directory to `sys.path` — CPython
does this for `python script.py`, but `runpy.run_path` does not — so IDF's tools can import their
siblings (`gen_esp32part`, `ldgen`, ...); `-m` and `-c` mode are unaffected.

The `tools` tags of `rules_foreign_cc` 0.17.0 (cmake 4.0.7 binary, ninja 1.12.1 binary,
make/m4/pkgconfig noop) are declared here for this module's own builds, but a non-root tag never
registers a toolchain and `tools.explicit()` is root-only — so a consumer that wants the pinned
cmake and ninja repeats the tags in its own root `MODULE.bazel`, where its tags suppress the
matching defaults (`examples/toolchains` does exactly that). For host/exec builds a consumer
also registers the hub from its root (`use_repo(cc, "cc_toolchains")` +
`register_toolchains("@cc_toolchains//:all")`) so those registrations precede `rules_cc`'s
autoconf fallback; the consumer-facing contract is in
[`docs/features/toolchains.md`](features/toolchains.md).

## Firmware: two build paths

`esp_idf_firmware(name, chip, srcs, sdkconfig)` (the public macro in `esp_idf/defs.bzl`) has two
build paths behind one API and one provider. With a project `sdkconfig` it takes the **source
path**: ESP-IDF's own CMake build of the sources. Without `sdkconfig` it takes the **prebuilt
path**: a native link against Espressif's prebuilt ESP-IDF v6.1.1 libraries. Both paths return
`EspIdfFirmwareInfo`, so flash, monitor and QEMU do not know which path built the firmware.

### The source path

The source path expands to five targets, one per stage of the build:

1. **`esp_idf_toolchain_bundle`** (`esp_idf/private/toolchain_bundle.bzl`) — a rule-level
   transition to `//esp_idf/platforms:<chip>` that resolves `@bazel_tools//tools/cpp:toolchain_type`
   there and returns `EspIdfToolchainBundleInfo`: the exec-root-relative `bin_dir` of the chip
   compiler (from the toolchain's `<tool_prefix>gcc` `File`, never an `external/<repo>` string)
   and the tool prefix.
2. **`esp_idf_project_tree`** (`esp_idf/private/project.bzl`) — declares the project's files under
   one common directory: a top `CMakeLists.txt` (`cmake_minimum_required(VERSION 3.16)` +
   `include($ENV{IDF_PATH}/tools/cmake/project.cmake)` + `project(<name>)`), `main/` with the
   `srcs` and a generated `idf_component_register`, the firmware's components as
   `components/<name>/` directories (each with its own generated `idf_component_register`,
   deps ordered first — see *Components* below), and `sdkconfig.defaults` with
   `CONFIG_APP_REPRODUCIBLE_BUILD=y` and `CONFIG_IDF_TARGET="<chip>"` appended. A `partitions`
   CSV goes into the project and the effective sdkconfig gets
   `CONFIG_PARTITION_TABLE_CUSTOM=y` and `CONFIG_PARTITION_TABLE_CUSTOM_FILENAME="partitions.csv"`.
   The files are
   declared individually, not as one TreeArtifact, so `rules_foreign_cc`'s `detect_root` finds the
   project root.
3. **The sdkconfig target check** (`esp_idf/private/sdkconfig_target_check.sh`) — an action that
   fails the build before CMake runs when the project sdkconfig names a target other than `chip`;
   the message names both values. sdkconfig contents are not visible at analysis, which is why the
   check is an action (its stamp is a `build_data` input of the CMake action).
4. **`esp_idf_source_build`** (`esp_idf/private/source_build.bzl`) — the build itself: one opaque
   `rules_foreign_cc` `cmake()` action. It runs in the **host configuration** because
   `rules_foreign_cc` 0.17.0 fails for an xtensa or riscv32 target platform
   ("target_arch is unknown"); the chip compiler reaches it only through the action's `PATH` —
   IDF's `toolchain-<chip>.cmake` picks `xtensa-esp32-elf-gcc` by name. The host zig toolchain's
   values that `rules_foreign_cc` fills into the CMake cache are cleared (`CMAKE_AR`,
   `CMAKE_RANLIB`, the `CMAKE_*_FLAGS` and `CMAKE_*_LINKER_FLAGS` entries), because they break the
   chip compiler, and the dynconfig gcc drivers run through wrapper scripts that set
   `GCC_EXEC_PREFIX` (they otherwise resolve their install prefix to the build machine's absolute
   path). The action's `PATH` is a per-chip shim directory (`source_path_shim_<chip>` in
   `esp_idf/private`) — a `git` that exits 1 (IDF must never see host git), the pinned ninja (the
   bootloader is an ExternalProject and finds ninja only through `PATH`), `python` and
   `idf_python` (the hermetic launcher; IDF's `gdbinit.cmake` runs a bare `python`), and one exec
   wrapper per tool of the chip archive under its prefixed name: the gcc drivers (with
   `GCC_EXEC_PREFIX`) and `ar`, `ranlib`, `nm`, `objcopy`, `objdump`, `ld`, `readelf`, `strip`, …
   — followed by `/usr/bin:/bin`. CMake looks for `<prefix>ar` and the other binutils in the
   compiler's directory, so the app and the bootloader ExternalProject both resolve every
   `CMAKE_AR`/`CMAKE_OBJCOPY`/`CMAKE_OBJDUMP`/… to the chip toolchain, never to `/usr/bin` (whose
   macOS `ar`, `ranlib` and `objdump` read no ELF). The wrappers exec the real path rather than
   symlinking it: on macOS the xtensa toolchain's per-chip tools are one dispatcher that reads the
   chip from its `argv[0]` name and runs the generic `xtensa-esp-elf-*` tool next to that path.
   Its environment carries `IDF_PATH` (a relative symlink
   into `@esp_idf_src`, computed from `Label`s — never a hardcoded `external/<repo>` path),
   `IDF_COMPONENT_MANAGER=0`, `IDF_SKIP_CHECK_SUBMODULES=1`, `IDF_VER=v6.1.1` and `PYTHON` (the
   hermetic `idf_python` launcher, with `PYTHON_DEPS_CHECKED=1`), and pins `SDKCONFIG` into the
   build tree (IDF would otherwise write the generated sdkconfig into the project tree, another
   rule's read-only output). A `postfix_script` copies `<name>.elf`, `<name>.bin`,
   `bootloader/bootloader.bin`, `partition_table/partition-table.bin` and `flasher_args.json` out
   of the build tree, spelled `$$BUILD_TMPDIR` / `$$INSTALLDIR` — the forms that survive both
   Bazel's make expansion and bash.
5. **`esp_idf_firmware_info`** — an action converts `flasher_args.json` into `flash_args.json`
   (decimal offsets, image names) through `idf_python`, and the rule returns
   `EspIdfFirmwareInfo`. The provider's `flash_args` dict maps the default single-app table's
   offsets (the chip's `bootloader_offset`, 0x8000, 0x10000) to the images; the converted
   `flash_args.json` is the ground truth for real offsets.

`EspIdfFirmwareInfo` is the one contract the later features read: flash, QEMU boot tests and
parity all consume the provider, never the build's file layout. The IDF source itself comes from
the `esp_idf` module extension, which creates `@esp_idf_src` from the pinned v6.1.1 release zip
(sha256 in `esp_idf/extensions.bzl`; `.git`, `docs`, `examples` and `**/test_apps` excluded).

### The prebuilt path

Without `sdkconfig` the macro expands to `esp_idf_prebuilt_build`
(`esp_idf/private/prebuilt_build.bzl`): the app is a `cc_binary` compiled and linked with the
chip's own gcc toolchain through `//esp_idf/platforms:<chip>` — no CMake, no IDF build tree.

The libraries come from four repositories the `esp_idf` module extension creates
(`@esp_idf_libs_esp32`, `@esp_idf_libs_esp32c3`, `@esp_idf_libs_esp32c6`, `@esp_idf_libs_esp32h2`),
one per chip, each the arduino-esp32 4.0.0 `<chip>-libs-4.0.0.zip` pinned with `sha256`. Their
BUILD files are **generated**: the `esp_idf_libs_repo` repository rule
(`esp_idf/private/libs_repo.bzl`) downloads the package, reads its `flags/*` (includes, defines,
C and C++ flags, linker scripts, archive list) and writes the BUILD file from
`esp_idf/private/libs.BUILD.tpl` plus `libs_build_content(chip, flags)`
(`esp_idf/private/libs_build.bzl`) — the pure generator that turns flag files into the
`cc_library(name = "idf")` copts/linkopts and the `:ld_scripts` target. The `:idf` library links
**every archive the package ships** inside one `--start-group`/`--end-group`: the `ld_libs`
archives in their order first, then the rest of the package's archives (glob order) — the group
lets the linker rescan until every reference resolves, so cross-referencing variant archives
(such as esp32c6's Zigbee stack, which no `-l` name covers) link regardless of glob order. A
version bump is a pin
change, not a rewrite.

The remaining outputs are ordinary Bazel actions on the chip toolchain's outputs:

- the app `.bin` — `esptool elf2image` through `idf_python`, with the flash settings
  (`EspIdfLibsSettingsInfo` from the generated `:settings` target,
  `esp_idf/private/libs_settings.bzl`) the package's `sdkconfig` selects, written into the image
  header the way the package's own lib-builder did;
- the bootloader `.bin` — the packages ship `bin/bootloader_<mode>_<freq>.elf` (the generated
  `:bootloader_elf` target); the rule takes the one the package's `sdkconfig` selects and
  converts it with `esptool elf2image`;
- the partition table `.bin` — `gen_esp32part` (through `idf_python`) over the `partitions` CSV
  the firmware names, or IDF's default single-app table from `@esp_idf_src` when none is set;
- `flash_args` at the chip's `bootloader_offset`, `0x8000` and `0x10000`, like the source path's.

The path cannot take a custom `sdkconfig` (the configuration is the package's own). It refuses
`managed_components` in **analysis** — the message says to add an `sdkconfig` — while local
components and a custom partition table work (see *Components* below).

### Components

A user component is one provider, `EspIdfComponentInfo`
(`esp_idf/private/component.bzl`, exported as `esp_idf_component` from `esp_idf/defs.bzl`),
read by both build paths: the source path renders it as an IDF component directory
(`components/<name>/` with a generated `CMakeLists.txt` that calls `idf_component_register`,
its `requires`/`priv_requires` as `REQUIRES`/`PRIV_REQUIRES`, its transitive `deps` ordered
first), and the prebuilt path links it as a `cc_library` — a header-only public-headers
library reached through `CcInfo`, with the component's sources compiled by the app's
`cc_binary` under the libs package's response files. The component rule compiles nothing
itself: it cannot know the chip.

Managed (registry) components come from the `esp_idf.components` tag of the `esp_idf` module
extension (`esp_idf/extensions.bzl`). The tag parses `dependencies.lock` with
`parse_dependencies_lock` (`esp_idf/private/components_lock.bzl`, a pure function — the build
is a pure function of the lock, never resolved against a newer version) and creates one
repository per locked component, exposed through the `@idf_components` hub as
`//<namespace>__<name>`. Each hub subpackage exposes a **`filegroup`** over the component
repository's archive — not an `alias`, which is transparent in analysis and would make every
managed component's `target.label.name` read as the repository's `:src`, so two managed
components collide on the name `src`; the filegroup keeps the hub's own label, whose
`<namespace>__<name>` the project tree splits into the component name. Each repository
cross-checks the registry's API record for the locked
version against the lock's `component_hash` and pins the archive bytes with the `sha256` the
tag records (the lock's `component_hash` is the Component Manager's directory hash, which a
repository rule cannot recompute) — a locked component without a recorded sha256 fails, never
silently downloaded. The repositories are fetched by Bazel, not by a build action
(`IDF_COMPONENT_MANAGER=0` stays); they reach only the source path's project tree as
`components/<name>/` directories, and the prebuilt rule refuses them in analysis. The lock is
written by the developer command `bazel run //esp_idf:update_components`
(`esp_idf/private/update_components.sh`), which runs the hermetic IDF Component Manager from
`idf_pip` — the one place that reaches the registry, never a build action, never CI.

### Flash and monitor

Every `esp_idf_firmware` gets two `bazel run` targets, `<name>.flash` and `<name>.monitor`
(`esp_idf/private/flash.bzl`, launcher templates `flash.sh.tpl` / `monitor.sh.tpl`). Both are
executable rules that read only `EspIdfFirmwareInfo` — the chip, the ELF and the ordered
`flash_args` — and, for the monitor, the chip's `EspIdfToolchainBundleInfo`; they never rebuild or
inspect the firmware path (prebuilt or source). Their launchers run `idf_python -m esptool` and
`idf_python -m esp_idf_monitor` from the `idf_pip` lock, with the firmware files and toolchain
bundle in runfiles — never a host Python. `--dry-run` on the flash launcher prints the esptool
command line and runs nothing, which is how CI (no serial device) proves the command; extra
arguments pass through to the tool. Consumer surface:
[`docs/features/flash-and-monitor.md`](features/flash-and-monitor.md).

## QEMU

The emulator of the boot tests is Espressif's QEMU fork, tag `esp-develop-9.2.2-20260417`,
built from source on the zig host toolchain — never the prebuilt Espressif binary, which loads
14+ host shared libraries (SDL2, slirp, pulseaudio, sndfile, FLAC, vorbis, …) and would pin the
CI hosts to them. The build configures `--target-list=xtensa-softmmu,riscv32-softmmu` with SDL,
audio, slirp, gtk, vnc and opengl off, and statically links its dependencies (every one built
with `--default-library=static`): `ldd` on the binaries shows only the host libc components of
the zig target, and on macOS `otool -L` shows only `libSystem.B.dylib`.

`esp_idf/qemu/build.bzl` holds the two rules that do it: `qemu_deps` builds the dependency
prefix (meson and autotools builds driven by `build_deps.sh`), and `qemu` runs QEMU's own
configure and its vendored meson 1.5.0 wheel with `rules_foreign_cc`'s pinned ninja
(`build_qemu.sh`). Both compile with the zig host toolchain under the **target triple the
toolchain declares** — the hub's `cc.target` triple (e.g. `x86_64-linux-gnu.2.28`), read from
`target_system_name` and preferred over Bazel's default `target_gnu_system_name` form, which
appended to the glibc version yields a triple zig 0.17.1 rejects (`unknown` vendor); the
`target_gnu_system_name` logic stays as the fallback for toolchains that declare no
`target_system_name`. Every source archive is pinned with `sha256` in `esp_idf/qemu/sources.bzl`
and downloaded by the `esp_idf` module extension (`qemu_sources()` there — the same extension
that creates `@esp_idf_src`); the build rules read them through `Label`s, never hardcoded
`external/<repo>` paths. pixman, which has no GitHub mirror and whose upstream hosts time out on
GitHub's runners, is fetched first from this repository's `source-mirror` release asset (the
byte-identical release tarball, same sha256), with the upstream hosts as fallbacks. The pinned
sources:

| Source | Version / revision | Why |
|---|---|---|
| Espressif QEMU fork | `esp-develop-9.2.2-20260417` | the emulator; the esp32 and esp32c3 machines |
| glib | 2.84.4 | QEMU's core event/IO library |
| zlib | 1.3.1 (+ wrapdb `zlib_1.3.1-1` meson patch) | glib and QEMU compression |
| pkgconf | 2.3.0 | the pkg-config of every meson setup and of QEMU's configure |
| libffi | gstreamer's meson port (reports 3.2.9999; glib needs ≥ 3.0.0) | glib's FFI |
| pcre2 | 10.44 (+ wrapdb `pcre2_10.44-2` patch) | glib regexes (built as a glib subproject) |
| pixman | 0.44.2 | QEMU's display setup |
| dtc | 1.7.0 (only `libfdt`, compiled directly) | the riscv32 machines' flattened device tree |
| gvdb | revision `2b42fc75` (glib's own pin) | glib subproject |
| proxy-libintl | revision `33934de` (glib's own pin) | glib's libintl fallback (macOS) |
| keycodemapdb | revision `f5772a62` (QEMU's own pin) | QEMU subproject: the keymaps |
| berkeley-softfloat-3 | revision `b64af41c` (QEMU's own pin) | QEMU subproject: TCG float tests |
| berkeley-testfloat-3 | revision `e7af9751` (QEMU's own pin) | QEMU subproject: TCG float tests |
| libgpg-error | 1.62 | libgcrypt's prerequisite |
| libgcrypt | 1.12.5 | the esp32 machine's flash-encryption, AES and RSA models |
| GNU libiconv | 1.19.1 (macOS host only) | glib's iconv: macOS keeps the system iconv outside libSystem |

The glib subproject sources (pcre2, gvdb, proxy-libintl) and the QEMU subproject sources
(keycodemapdb, softfloat, testfloat) are overlaid into their parent trees by the build script —
what the parents' own wrap files would fetch, with glib's and QEMU's `packagefiles` patches
applied — so no build action ever downloads anything.

On a **macOS host** the same build runs against zig's bundled darwin libc, which ships neither
the macOS SDK's frameworks nor a few Apple headers. The darwin-only parts of the two scripts keep
it hermetic and correct:

- **No host compiler.** glib's darwin block (`add_languages('objc')` and its Carbon/Cocoa probes)
  is skipped, and QEMU's configure gets `--objcc=` the zig wrapper with Cocoa, CoreAudio, HVF and
  vmnet disabled (QEMU's only `.m` sources) — otherwise meson takes the host's Xcode clang off
  `PATH`. QEMU's CoreFoundation/IOKit dependencies are empty: their only user, the host
  block-device code, is compiled only when IOKit's headers are found. The build takes QEMU's
  `-unsigned` emulator targets, whose signed counterparts run the host's `codesign`, `Rez` and
  `SetFile`; zig's linker signs arm64 Mach-O ad hoc itself.
- **Header and link shims** for what zig's darwin libc lacks, with Apple's declarations and the
  symbols resolved through zig's `libSystem.tbd`: `arpa/nameser.h` (glib's own `__BIONIC__`
  definitions), `resolv.h`, `fstab.h` (glib's mount table) and `util.h` (QEMU's `openpty`). glib runs with `-Dxattr=false` and QEMU with `--disable-virtfs`
  (no `sys/xattr.h`); `block/file-posix.c` always includes `sys/mount.h` on Apple.
- **iconv from source.** macOS keeps iconv outside libSystem (`/usr/lib/libiconv.2.dylib`), so
  the dependency prefix carries GNU libiconv, built static. `qemu_deps` takes it through a
  `select` on `@platforms//os:macos` (`libiconv_src` in `esp_idf/qemu/BUILD.bazel`), so a Linux
  host never fetches it and glib keeps glibc's iconv there. GNU's `iconv.h` renames `iconv_open`
  to `libiconv_open`, so meson's builtin iconv check fails against libSystem and glib's
  `dependency('iconv')` takes `include/iconv.h` and `lib/libiconv.a`; QEMU links the archive
  through glib's `.pc`.
- **Availability.** A bare meson `has_function` is a link check against `libSystem.tbd` and never
  sees the headers' availability attributes, so a function newer than the deployment target
  links weak and is null at run time. glib's `pipe2` (macOS 27+) is dropped from its probes and
  QEMU's `strchrnul` (15.4+) probe includes its header. Both builds compile with
  `-Werror=unguarded-availability-new`, so any other such call fails the build instead of
  crashing the emulator.

`esp_idf_qemu_test` (`esp_idf/private/qemu_test.bzl`, exported from `esp_idf/defs.bzl`) reads
only `EspIdfFirmwareInfo` and `CHIPS`: it picks `qemu_system_<arch>` by the chip's `arch`,
fails at analysis when the chip's `qemu_machine` is `None` (esp32c6, esp32h2), and generates a
test script that runs `esp_idf/private/qemu_runner.py` — which merges the flash images into one
4 MB image with `esptool merge-bin` through `idf_python`, boots
`qemu-system-<arch> -nographic -machine <qemu_machine> -drive file=<image>,if=mtd,format=raw
-nic none` (with `-L` pointed at the chip ROMs of the build), and passes when every `--expect`
text appears on the UART in order before `--timeout`; else it prints the first missing expect
and the UART log. The runner logic is tested against a fake emulator
(`//esp_idf/private:qemu_runner_test`); the build by the machines query
(`//esp_idf/qemu:qemu_machines_test`); the whole chain by `examples/hello_esp32//:boot_test`.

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
(see *Toolchains and Python* above). `examples/hello_esp32` builds one `main/hello.c` two ways —
the source path (`:hello_esp32_src`) and the prebuilt path (`:hello_esp32_pre`) — and boots both
in QEMU. `examples/components` adds a local component, the managed `espressif/led_strip` and a
custom partition table on top of both paths (its MODULE carries the `esp_idf.components` tag).
`examples/zigbee_ed_esp32c6` (a Zigbee end device on the prebuilt path) and
`examples/zigbee_zc_esp32h2` (a Zigbee coordinator on the source path, two pinned managed
components) are build-only — their chips have no QEMU machine, and their `esp_idf_qemu_test`s
fail at analysis naming the chip.

### CI

`.github/workflows/ci.yml` runs on Linux x86_64, Linux arm64 and macOS arm64 (`ubuntu-latest`,
`ubuntu-24.04-arm`, `macos-latest`) for `main`, ready-for-review PRs and manual dispatch.

Whether a run executes the build checks is decided by a `gate` job that always runs and reads the
PR's **current** draft state from the API: a `pull_request` payload's `draft` field is a snapshot,
and the run created at the ready transition could carry `draft: true` and skip every job. Each
build job gates on `needs.gate.outputs.build`; drafts run no build checks, and
`.github/workflows/forcebuild.yml` starts them on a `#forcebuild` PR comment (it dispatches
`ci.yml` and `parity.yml`).

- `root (<os>)` — `bazel build //...` and `bazel test //...` in the root module, per runner;
- `hermeticity` — every example builds with `--repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`, no
  produced `.elf`/`.bin` embeds a build-machine path (`strings` over every output, checking the
  build-path markers plus `/usr/include` and the checked-out tree; bare `/home/` and `/Users/`
  are not checked because ESP-IDF's prebuilt archives embed the build machines' own home paths),
  the stripped-`PATH` build passes (`tests/source_build_stripped_path.sh`) and the rebuild-scope
  check passes (`tests/source_build_rebuild_scope.sh`);
- `discover examples` — one entry per `examples/*/MODULE.bazel`, so a new example workspace
  becomes its own check with no workflow edit;
- `example (<name>, <os>)` — `tests/run_examples.sh <name>` for each discovered example on each
  runner, in all of its modes; the Linux x86_64 `hello_esp32` job also uploads the source-path
  images (`app.elf`, `app.bin`, `bootloader.bin`, `partition-table.bin`) as the `hello_esp32_src`
  artifact — parity evidence for a failing check, consumed by nothing.

`.github/workflows/parity.yml` proves the source path against the reference build: one job builds
`examples/hello_esp32`'s `:hello_esp32_src` with Bazel, another builds the same `main/hello.c`
with the same `sdkconfig.defaults` (plus the forced `CONFIG_APP_REPRODUCIBLE_BUILD=y`) through a
minimal CMake project named after the firmware target — the name lands in the image's app
description — with `idf.py` in the `espressif/idf:v6.1.1` container (`IDF_COMPONENT_MANAGER=0`:
the minimal project fetches nothing), then `scripts/compare_parity.sh` compares the images. The
source path's output is **byte-identical** to idf.py's (`app.bin`, `bootloader.bin`,
`partition-table.bin` — sha256 recorded in the job log). The parity is a property of the rules:
the source-path CMake invocation passes no `CMAKE_BUILD_TYPE` (rules_foreign_cc would derive
Release from the exec configuration, and NDEBUG would compile out the assertions behind
`ESP_ERROR_CHECK` and FreeRTOS's stack checks, dropping `esp_err.o` and `stack_check.o` from the
image), and ldgen's archive inspection runs the chip toolchain's own `objdump` through its
wrapper in the PATH shim of `esp_idf/private/source_build.bzl` (through the
`esp_idf_toolchain_bundle` Label) — never `/usr/bin/objdump`, which reads no xtensa ELF.

Bazelisk is installed from a sha256-pinned release, matched per runner OS and arch; the Bazel
repository cache keys include the runner OS and arch (each host needs different toolchain
archives), and on macOS the cached path is `/private/var/tmp/_bazel_runner/cache/repos`, since
Bazel keeps its output user root under `/private/var/tmp` there. The `idf_pip` hub in `MODULE.bazel` pins `pip.parse`'s `target_platforms` to all three
hosts (`linux_x86_64`, `linux_aarch64`, `osx_aarch64`), so the hub resolves wheels no matter which
host evaluates the module.
