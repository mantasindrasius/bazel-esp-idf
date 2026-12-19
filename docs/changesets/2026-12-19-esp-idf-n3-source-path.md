# esp_idf_firmware source path — ESP-IDF v6.1.1 from source, hermetically

**Date:** 2026-12-19
**Type:** Feature
**Files:** `esp_idf/defs.bzl`, `esp_idf/extensions.bzl`, `esp_idf/private/providers.bzl`,
`esp_idf/private/toolchain_bundle.bzl`, `esp_idf/private/project.bzl`,
`esp_idf/private/source_build.bzl`, `esp_idf/private/sdkconfig_target_check.sh`,
`esp_idf/private/flash_args.py`, `esp_idf/private/idf_python.py`, `esp_idf/private/BUILD.bazel`,
`MODULE.bazel`, `tests/checks/esp_image.sh`, `tests/checks/no_build_paths.sh`,
`examples/hello_esp32/`, `tests/source_build_stripped_path.sh`,
`tests/source_build_rebuild_scope.sh`, `.github/workflows/ci.yml`

`esp_idf_firmware(name, chip, srcs, sdkconfig)` runs the real ESP-IDF v6.1.1 CMake build in one
`rules_foreign_cc` action and returns `EspIdfFirmwareInfo` (ELF, app `.bin`, bootloader,
partition table, flash offsets). The first chip is esp32; the build is hermetic (no host git,
Python, cmake, ninja or compiler) and reproducible on a stripped `PATH`.

## Decisions carried out of the changeset

- **The five stages are one contract** (`toolchain_bundle` → `project_tree` → sdkconfig target
  check → `source_build` → `firmware_info`): none is observable alone. See
  [Architecture § Firmware: the source path](../architecture.md#firmware-the-source-path).
- **The "no host paths" check greps Bazel's build markers, not `/home/` and `/Users/`.** IDF
  v6.1.1 ships prebuilt archives whose debug info carries the build machines' paths of Espressif's
  own CI, and those blobs are linked into every firmware — no build configuration can remove them.
  At the Green review this was refined once more: the pattern now also covers the Bazel output
  base through the `_bazel_` marker (`~/.cache/bazel/_bazel_<user>/…` on Linux,
  `/private/var/tmp/_bazel_<user>/…` on macOS), where external repositories live. The built ELF
  carries none of the markers.
- **`esp_idf/private/idf_python.py` gained the script-dir-on-`sys.path` fix in this PR.** A
  predecessor-owned file (n2's launcher): `runpy.run_path` does not put the script's directory on
  `sys.path`, but CPython does, and IDF's tools import their siblings. `_run_script` now prepends
  it; `-m` and `-c` are untouched, and `idf_python_test` still passes.
- **The example's `MODULE.bazel` was rewired for the `bazel_cc_hermetic` H1 pin**: it repeats the
  `rules_foreign_cc` `tools` tags and registers the cc hub **and** the Python toolchain from the
  example root — a non-root module's `register_toolchains` is ignored, and without the Python
  registration the `idf_pip` wheels did not resolve.
- **`SDKCONFIG` is pinned into the build tree** (`$$BUILD_TMPDIR/sdkconfig`): IDF would otherwise
  write the generated sdkconfig next to `CMAKE_SOURCE_DIR`, the project tree — another rule's
  read-only action output.
- **The CMake action is `-GNinja` explicitly and the project carries
  `cmake_minimum_required(VERSION 3.16)`**: rules_foreign_cc's Linux default generator is Unix
  Makefiles, whose make is this module's noop, and CMake 4.0.7 refuses a project without a
  minimum-version line (CMP0000).
- **The dynconfig gcc drivers run through wrapper scripts** that set `GCC_EXEC_PREFIX` to the
  compiler archive's `lib/gcc/`; the archive's other tools need no prefix.
- **Git is hidden with a shim**, not by trimming `/usr/bin` (other tools there are needed by
  `rules_foreign_cc`'s scripts). `IDF_COMPONENT_MANAGER=0` keeps the build offline; the IDF source
  is the pinned v6.1.1 release zip in the `esp_idf` module extension.
- **`EspIdfFirmwareInfo.flash_args` is built from the default single-app table's offsets** (the
  chip's `bootloader_offset`, 0x8000, 0x10000); the converted `flash_args.json` is the ground
  truth for real offsets.
