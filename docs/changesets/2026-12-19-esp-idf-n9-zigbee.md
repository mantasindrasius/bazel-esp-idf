# Zigbee end device (esp32c6, prebuilt) and coordinator (esp32h2, source) with predecessor-code fixes

**Date:** 2026-12-19
**Type:** Feature (with three bug-level fixes to green predecessor code)
**Files:** `examples/zigbee_ed_esp32c6/`, `examples/zigbee_zc_esp32h2/`, `esp_idf/private/libs_build.bzl`, `esp_idf/extensions.bzl`, `esp_idf/private/project.bzl`, `esp_idf/qemu/build.bzl`, `docs/`

PR #10 of the `#esp-idf` stack (node n9, 9/10).

Two Zigbee example workspaces, no new rule surface. `examples/zigbee_ed_esp32c6` is a Zigbee end
device (the IDF/esp-zigbee light-bulb example, ported) on the **prebuilt** path: `chip =
"esp32c6"`, no `sdkconfig`, the stack linked from the `esp32c6-libs-4.0.0` package
(`CONFIG_ZB_ENABLED=y`, `CONFIG_ZB_ZED=y`, the esp-zigbee variant archives). It uses the modern
`esp_zigbee.h` API the package serves (`esp_zigbee_init`/`esp_zigbee_start`/
`esp_zigbee_launch_mainloop`). `examples/zigbee_zc_esp32h2` is a Zigbee coordinator on the
**source** path: `chip = "esp32h2"`, `sdkconfig.defaults` with `CONFIG_ZB_ENABLED=y`,
`CONFIG_ZB_ZCZR=y` and `CONFIG_ZB_SDK_1xx=y` (the classic `esp_zb_*` API's Kconfig gate), the
managed `espressif/esp-zigbee-lib` 2.1.1 and `espressif/esp-zboss-lib` 1.6.9 pinned in
`dependencies.lock` with archive `sha256`s in the `esp_idf.components` tag, and a custom
`partitions.csv` with the `zb_storage` and `zb_fct` partitions. Each example carries four tests:
ELF e_machine 243, a valid chip image, the Zigbee entry symbol in `.symtab`
(`esp_zigbee_init` on the ZED, `esp_zb_init` on the ZC), and an `esp_idf_qemu_test` that fails
at analysis naming the chip (both chips have `qemu_machine = None`).

Green found four bug-level gaps in predecessor code, each fixed and recorded as a deferred
answer, all stated as current behaviour in the wrapped docs:

- `esp_idf/private/libs_build.bzl` — the generated `:idf` library's link group now covers every
  archive the package ships (`_GROUP = _ARCHIVES + [lib for lib in _LIBS if lib not in
  _ARCHIVES]`), so cross-referencing variant archives such as esp32c6's Zigbee stack resolve
  regardless of glob order; every prebuilt-path firmware links through it
  (`examples/zigbee_ed_esp32c6` 4/4, `examples/hello_esp32` re-proven 11/11).
- `esp_idf/extensions.bzl` — the components hub's subpackages expose a `filegroup` over the
  component archive instead of an `alias`; aliases are transparent in analysis, so two managed
  components collided on the tree directory name `src`. The consumer-facing label
  (`@idf_components//espressif__<name>`) is unchanged; `examples/components` re-proven.
- `esp_idf/private/project.bzl` — the duplicate-component-name `fail` messages now interpolate
  the component name (the message strings were concatenated before `.format()` ran, so the
  placeholder never filled).
- `esp_idf/qemu/build.bzl` — `_zig_target` prefers the toolchain's declared
  `target_system_name` (the hub's `cc.target` triple) over `target_gnu_system_name`, which the
  hub's generated `cc_toolchain` never sets; without this every fresh QEMU dependencies build
  failed with zig 0.17.1 rejecting the leaked default triple. Warm caches had hidden it from
  every green run since the zig pin; `//esp_idf/qemu:qemu_deps` re-proven from a cold tree.

Verification (V1, fail→pass, `bazel --nohome_rc`): `bazel build //...` (38 targets),
`bazel test //esp_idf/...` (13/13), `tests/run_examples.sh zigbee_ed_esp32c6` (4/4),
`tests/run_examples.sh zigbee_zc_esp32h2` (4/4), `tests/run_examples.sh hello_esp32c3` (7/7,
the riscv regression check for the shared-rule edits), `buildifier` on the changed files clean.
The four red fixtures of the red commit pass 8/8 in both `test //...` and `test -c opt //...`
modes.

**Deferred answers** — decided under `#yolo`, awaiting review at wrap:
- `docs/deferred-answers/2026-12-19-esp-idf-n9-libs-link-group.md` — the ZED failed to link: the
  link group covered only the `-l` archives → extend the generator's link group to every shipped
  archive (asker: `/green` row `[wf 3]`).
- `docs/deferred-answers/2026-12-19-esp-idf-n9-components-hub-naming.md` — two managed components
  collided on the analysis name `src` → hub subpackages expose a `filegroup`, not an `alias`
  (asker: `/green` row `[wf 3]`).
- `docs/deferred-answers/2026-12-19-esp-idf-n9-qemu-zig-target.md` — every fresh QEMU deps build
  failed on a triple zig rejects → prefer the toolchain's declared target triple, keep the old
  logic as fallback (asker: `/green` row `[wf 3]`).

The Product record (`docs/deferred-answers/2026-12-19-esp-idf-n9-prebuilt-zigbee-api.md`, the
ZED's `esp_zigbee.h` API) is in the changelog entry.
