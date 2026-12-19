# Prebuilt path — `esp_idf_firmware` without `sdkconfig` links arduino-esp32 4.0.0 libs

**Date:** 2026-12-19
**Type:** Feature
**Branch note:** after the stack-order restore (PRs #4 and #5 merged into `main`), this branch sits
on `pr-5-esp-idf` (`9a56a4b`); it was rebased onto it from the temporary `pr-4-esp-idf` base.

**Files:** `MODULE.bazel`, `esp_idf/defs.bzl`, `esp_idf/extensions.bzl`, `esp_idf/private/libs_build.bzl`,
`esp_idf/private/libs_repo.bzl`, `esp_idf/private/libs.BUILD.tpl`, `esp_idf/private/libs_settings.bzl`,
`esp_idf/private/prebuilt_build.bzl`, `esp_idf/tests/`, `examples/hello_esp32/`,
`examples/esp_idf_legacy/` (deleted)

PR #7 of the `#esp-idf` stack (node n6, 6/10).

`esp_idf_firmware` without `sdkconfig` no longer fails at analysis with "the prebuilt path is not
available yet": the macro's no-`sdkconfig` branch expands to `esp_idf_prebuilt_build`, which
compiles the app as a `cc_binary` on the chip toolchain (`//esp_idf/platforms:<chip>`) and links
it against `@esp_idf_libs_<chip>//:idf`. The `esp_idf` module extension creates the four
repositories from arduino-esp32 4.0.0 `<chip>-libs-4.0.0.zip` archives, each pinned with
`sha256`; `esp_idf_libs_repo` reads each package's `flags/*` and writes its BUILD file through
the pure, unit-tested generator `libs_build_content` (`//esp_idf/tests:libs_build_test`), so no
hand-written 562-line BUILD file survives. The app image and the bootloader image come from
`esptool elf2image` actions through `idf_python` (the bootloader from the package's shipped
`bin/bootloader_<mode>_<freq>.elf`), the partition table from `gen_esp32part` over IDF's default
single-app table in `@esp_idf_src`. Both build paths return `EspIdfFirmwareInfo`; the source-path
code is unchanged. `MODULE.bazel` gained a `bazel_dep(name = "rules_cc")` (Bazel 9 removed the
native cc rules; the macro and the generated BUILD files load `cc_binary`/`cc_import` from
`@rules_cc`).

`examples/esp_idf_legacy` (the IDF 5.5 example inherited from `bazel_cc_hermetic`, with its gcc
14.4 `cc` tags) was deleted in the same change that proved the replacement:
`examples/hello_esp32:hello_esp32_pre` builds the same `main/hello.c` on the IDF 6.1.1 prebuilt
libs and passes ELF-machine, image, symbol (`app_main`, `call_start_cpu0`, `esp_log`) and QEMU
boot tests beside the source-path ones. The IDF5-vs-IDF6 deferred answer
(`docs/deferred-answers/2026-11-28-esp-idf-generation-idf5-vs-idf6.md`) was deleted as
superseded in the same commit — the code the answer was built into is gone.

**Deferred answers** — decided under `#yolo`, awaiting review at wrap:

- `docs/deferred-answers/2026-12-19-esp-idf-prebuilt-bootloader-source.md` — where does the
  prebuilt path get its bootloader, the libs packages shipping none? → a) build IDF's bootloader
  subproject from `@esp_idf_src` (superseded by the record below)
- `docs/deferred-answers/2026-12-19-esp-idf-prebuilt-bootloader-shipped.md` — Green re-verified
  the premise: all four 4.0.0 packages ship `bin/bootloader_<mode>_<freq>.elf`; use them
  instead? → a) use the shipped bootloader as its esptool image (supersedes the record above)
