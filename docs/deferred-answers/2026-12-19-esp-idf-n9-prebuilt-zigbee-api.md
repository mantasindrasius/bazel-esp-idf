# 2026-12-19 — which esp-zigbee API the esp32c6 ZED firmware uses

**Kind:** Product
**Source:** `docs/1-WIP/2026-12-19-esp-idf-n9-zigbee.md` (PR #10, stack `#esp-idf` node 9/10)
**Asked by:** `/green` row `[wf 3]` — Zigbee examples
**Touches:** `examples/zigbee_ed_esp32c6/main/zigbee_ed.c`, `examples/zigbee_ed_esp32c6/BUILD.bazel`
**Status:** Awaiting supervisor
**Decision:** b) modern `esp_zigbee.h` API — asker's pick

## Question

The changeset plans the esp32c6 end device as the IDF light-bulb port with the classic esp-zigbee
API (`esp_zb_init`, `esp_zb_start`, `esp_zb_stack_main_loop`) and the acceptance symbols test
asserts `esp_zb_init` in the ELF. The arduino-esp32 4.0.0 `esp32c6-libs` package the prebuilt path
links actually ships esp-zigbee-lib 2.x, whose application API is `esp_zigbee.h`
(`esp_zigbee_init`, `esp_zigbee_start`, `esp_zigbee_launch_mainloop`). The classic `esp_zb_*`
names exist there only in the package's `compat/` layer, which is unreachable from an app:

- the compat headers are gated on `CONFIG_ZB_SDK_1xx`, which nothing in the package defines
  (not in `flags/defines`, not in the variant `sdkconfig.h`);
- the compat headers are internally inconsistent with the include flags the package ships
  (`compat/platform/esp_zigbee_platform.h` includes `esp_zigbee_type.h`, which is one directory
  up and not on the include path), and the include path is package data;
- adding the missing `-I` would mean touching the n6 libs generator or the app compile flags,
  beyond this changeset's declared rule scope.

Which API does the ZED example use?

## Options as asked

| | Option | Consequence |
|---|---|---|
| a) | keep the classic API: define `CONFIG_ZB_SDK_1xx` in the app and extend the libs generator's include dirs | touches n6-owned `libs_repo.bzl`/`libs_build.bzl` beyond "a wrong data value"; the compat layer stays deprecated upstream (`#warning`) |
| b) **(recommended)** | port the app to the modern `esp_zigbee.h` API the package serves; the symbols test asserts `esp_zigbee_init` instead of `esp_zb_init` | one red test's asserted symbol changes (this PR's own test, same assertion strength); the app matches what the package actually ships |
| c) | halt the Green row and ask before writing the app | blocks the whole node on a symbol-name choice |

**Asker's pick:** b) — the tree wins over the plan's API assumption; the firmware links the real
shipped SDK, the test keeps asserting a real Zigbee entry symbol plus `app_main`.

## What was built on it

- `examples/zigbee_ed_esp32c6/main/zigbee_ed.c` — `esp_zigbee_config_t` ZED config,
  `esp_zigbee_init`/`esp_zigbee_start`/`esp_zigbee_launch_mainloop`,
  `ezb_app_signal_add_handler` signal handler.
- `examples/zigbee_ed_esp32c6/BUILD.bazel` — `zigbee_ed_esp32c6_symbols_test` asserts
  `app_main` + `esp_zigbee_init` (was `esp_zb_init`).
- The h2 coordinator is NOT affected in the same way: the registry-pinned esp-zigbee-lib 2.1.1
  (source path) has the same 2.x layout, but its `CONFIG_ZB_SDK_1xx` is a real Kconfig option, so
  the coordinator's `sdkconfig.defaults` switches the classic API on officially — its symbols
  test still asserts `esp_zb_init`. Only the prebuilt path has no channel for that option (the
  package's include flags and defines are fixed data), which is why this decision concerns it.

## To override

Option a) would restore the classic API: define the compat gate and add the compat include dir in
`esp_idf/private/libs_repo.bzl`/`libs_build.bzl`, revert the app to `esp_zb_*` calls, revert the
symbols test's second symbol to `esp_zb_init`. Roughly a one-hour change, no published surface.
