# esp_idf_component, pinned managed components and custom partition tables

**Date:** 2026-12-19
**Type:** Feature
**Files:** `esp_idf/defs.bzl`, `esp_idf/private/`, `esp_idf/extensions.bzl`, `esp_idf/BUILD.bazel`, `esp_idf/tests/`, `examples/components/`

PR #9 of the `#esp-idf` stack (node n8, 8/10).

New public surface: `esp_idf_component(name, srcs, hdrs, includes, requires, priv_requires,
deps)` (`esp_idf/private/component.bzl`, exported from `esp_idf/defs.bzl`) returns
`EspIdfComponentInfo` — one provider both build paths read. The source path
(`esp_idf/private/project.bzl`) puts each component (and its transitive `deps`, deps first)
under `components/<name>/` with a generated `CMakeLists.txt` calling `idf_component_register`;
the prebuilt path (`esp_idf/private/prebuilt_build.bzl`) compiles the sources with the app's
`cc_binary` under the libs package's response files and carries the public headers through a
header-only `cc_library` (`CcInfo`).

Managed components: `parse_dependencies_lock` (`esp_idf/private/components_lock.bzl`, a pure
function, unit-tested against an inline fixture lock) reads `dependencies.lock` without ever
resolving a version. The `esp_idf.components(manifest, lock, sha256s)` tag of the `esp_idf`
extension creates one repository per locked registry component — cross-checking the registry's
API record against the lock's `component_hash` and pinning the archive with the tag's `sha256`
(the lock's `component_hash` is the Component Manager's directory hash, not an archive
checksum) — behind the `@idf_components` hub. `esp_idf_firmware` gained the `components`,
`managed_components` and `partitions` attributes; managed components reach only the source
path, and the prebuilt rule refuses them in analysis with a message naming `add an sdkconfig`
(Review Focus 5, `//esp_idf/tests:managed_components_need_sdkconfig_test`). A `partitions` CSV
works on both paths: `CONFIG_PARTITION_TABLE_CUSTOM` on the source path, `gen_esp32part` on the
prebuilt path, the table at `0x8000` either way.

The lock is refreshed by `bazel run //esp_idf:update_components`
(`esp_idf/private/update_components.sh`): the hermetic Component Manager from `idf_pip`
solves the manifest and rewrites `dependencies.lock` — a developer command, the only place
that reaches the registry, never a build action, never CI. `examples/components` proves the
whole surface with five tests: symbols of the local `blink_led` in both ELFs,
`led_strip_new_rmt_device` (managed `espressif/led_strip` 3.1.1) in the source ELF, the
decoded custom table's 2 MB `factory` partition, and a QEMU boot on esp32. Green decisions
recorded in the changeset: the `sha256s` tag attribute (the directory-hash/ archive-pin
distinction), the example's `bazel_cc_hermetic` pin at `b7d08c0` (its red-step pin predated the
H1 cc-tags fix), the example's MODULE mirroring every consumer registration, the RF5 test
firmware's minimal `app_main`, and the lock regenerated through `update_components`.
