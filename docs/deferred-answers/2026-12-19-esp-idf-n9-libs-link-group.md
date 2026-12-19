# 2026-12-19 — the libs generator's link group covers every shipped archive

**Kind:** Technical
**Source:** `docs/1-WIP/2026-12-19-esp-idf-n9-zigbee.md` (PR #10, stack `#esp-idf` node 9/10)
**Asked by:** `/green` row `[wf 3]` — Zigbee examples
**Touches:** `esp_idf/private/libs_build.bzl`
**Status:** Awaiting supervisor
**Decision:** a) extend the generator's link group — asker's pick

## Question

The ZED firmware failed to link: `esp_zigbee.c.obj` (pulled from `libesp-zigbee.debug.a`) leaves
`ezb_core_init`, `ezb_nwk_*`, `ezb_plat_radio_*` undefined. Every missing symbol exists in the
package — in `libesp-zigbee-core.*.a` and `libesp-zigbee-idf.native.*.a` — but the generated
`:idf` cc_library links those archives only through its `deps` (`_DEPS`, glob order), and the glob
puts the core archives **before** the esp-zigbee archives that reference them. An archive already
scanned cannot resolve references created later; only the ld_libs `-l` archives went into the
existing `--start-group`, and no `-l` name covers the Zigbee variant archives.

Fixing it means editing `esp_idf/private/libs_build.bzl` — n6-owned code this changeset's scope
limits to "a wrong data value" (the declared rule files are `chips.bzl`, `prebuilt_build.bzl`,
`source_build.bzl`). Edit the generator anyway?

## Options as asked

| | Option | Consequence |
|---|---|---|
| a) **(recommended)** | extend the generated `--start-group` to cover every archive the package ships (ld_libs order first, then the rest of the glob) | one n6 file beyond the declared list; the group is the linker's own mechanism for cross-referencing archives; `hello_esp32` (the other prebuilt user) re-proven 11/11 |
| b) | halt the Green row and ask | the node stays blocked on a link-order bug in a wrapped, green predecessor |
| c) | rescope the ZED to the source path | contradicts the developer's binding decision: esp32c6 END DEVICE on the PREBUILT path |

**Asker's pick:** a) — the minimal quality fix; pr-8 is wrapped, so no successor can conflict, and
every prebuilt-path example is re-run.

**Known consequence (noted, not decided):** inside the group the first archive that defines a
shared symbol wins; for the Zigbee core variants that is `libesp-zigbee-core.zczr.debug.a` (glob
order), so the firmware links the ZCZR-compiled debug core and sets the ZED role at runtime
(`ezb_nwk_set_device_type`). A variant-selection policy (release/zed preferred) would be new
generator design for the package owner — flagged here, not built.

## What was built on it

- `esp_idf/private/libs_build.bzl` — generated BUILD emits
  `_GROUP = _ARCHIVES + [lib for lib in _LIBS if lib not in _ARCHIVES]`; `:idf`'s `data` and
  `--start-group` cover `_GROUP`.
- Every prebuilt-path firmware links through it: `examples/zigbee_ed_esp32c6` (4/4 pass),
  `examples/hello_esp32` (11/11 pass).
- `esp_idf/tests:libs_build_test` (the generator's unit test) passes unchanged.

## To override

Reverting the generator change (`git revert` of the hunk that adds `_GROUP`) puts the prebuilt
path back to deps-only archive linkage; the Zigbee ZED firmware then fails to link again. A
variant-selection policy would replace the glob tail of `_GROUP` with a chosen variant list.
