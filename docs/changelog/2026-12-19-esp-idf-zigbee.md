# Zigbee end device on esp32c6 and coordinator on esp32h2

**Date:** 2026-12-19
**Feature:** Zigbee

`bazel_esp_idf` now builds ESP Zigbee firmware for the two 802.15.4 chips. A Zigbee end device
(ZED) on esp32c6 builds on the prebuilt path — the `esp32c6-libs-4.0.0` package ships
`CONFIG_ZB_ENABLED=y`, `CONFIG_ZB_ZED=y` and the esp-zigbee libraries, which the generated
`:idf` library links through a link group that covers every archive the package ships. The
package serves the modern `esp_zigbee.h` API (`esp_zigbee_init`); the classic `esp_zb_*` compat
layer is not reachable on the prebuilt path. A Zigbee coordinator (ZC) on esp32h2 builds on the
source path: a project `sdkconfig.defaults` with `CONFIG_ZB_ENABLED=y`, `CONFIG_ZB_ZCZR=y` and
`CONFIG_ZB_SDK_1xx=y` (the classic `esp_zb_*` API's Kconfig gate), and the managed
`espressif/esp-zigbee-lib` 2.1.1 and `espressif/esp-zboss-lib` 1.6.9 pinned in
`dependencies.lock`. The components hub exposes each managed component as a `filegroup` (not an
`alias`), so a firmware with two managed components no longer collides on the component name.

Both roles are build-only: Espressif's QEMU has no machine for esp32c6 or esp32h2, and an
`esp_idf_qemu_test` on such a firmware fails at analysis with a message that names the chip. The
working examples are `examples/zigbee_ed_esp32c6` and `examples/zigbee_zc_esp32h2`, each with
ELF, image, symbol and QEMU-refusal tests.

**Bug fix to QEMU-from-source:** the QEMU dependencies build now compiles with the zig host
toolchain under the target triple the toolchain declares (`target_system_name`, the `cc.target`
triple). Before, `_zig_target` read `target_gnu_system_name`, which the hub's generated
`cc_toolchain` never sets — every fresh (cold-cache) QEMU dependencies build failed with
zig 0.17.1 rejecting the resulting triple (`x86_64-unknown-linux-gnu.2.28`); warm caches hid it
from earlier green runs.

**Deferred answers** — decided under `#yolo`, awaiting review at wrap:
- `docs/deferred-answers/2026-12-19-esp-idf-n9-prebuilt-zigbee-api.md` — which esp-zigbee API the
  esp32c6 ZED uses → the modern `esp_zigbee.h` API the package ships; the symbols test asserts
  `esp_zigbee_init` (asker: `/green` row `[wf 3]`).
