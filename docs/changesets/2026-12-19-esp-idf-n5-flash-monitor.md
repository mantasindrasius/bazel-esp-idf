# `bazel run` flash and monitor targets for `esp_idf_firmware`

**Date:** 2026-12-19
**Type:** Feature
**Files:** `esp_idf/defs.bzl`, `esp_idf/private/flash.bzl`, `esp_idf/private/flash.sh.tpl`,
`esp_idf/private/monitor.sh.tpl`, `esp_idf/private/BUILD.bazel`, `esp_idf/tests/BUILD.bazel`,
`esp_idf/tests/monitor_help_test.sh`, `examples/hello_esp32/BUILD.bazel`,
`tests/checks/flash_dry_run.sh`, `README.md`, `docs/architecture.md`,
`docs/features/flash-and-monitor.md`

Implemented PR #6 of the `#esp-idf` stack, node 5 of 10 (planned by `/plan-red`, greened by
`/green #glm`). Two new executable rules, `esp_idf_flash` and `esp_idf_monitor`
(`esp_idf/private/flash.bzl`), expand POSIX `sh` launcher templates
(`flash.sh.tpl`, `monitor.sh.tpl`) with `ctx.actions.expand_template`: the flash launcher runs
`idf_python -m esptool --chip <chip> write-flash` with one offset → image pair per entry of
`EspIdfFirmwareInfo.flash_args` in ascending offset order and forwards every extra argument
(esptool v5's `write-flash` spelling); it scans its arguments for `--dry-run`, removes it, and
either prints the command line (runfiles paths) or `exec`s it; the monitor launcher runs
`idf_python -m esp_idf_monitor` with the firmware ELF and — through the optional
`toolchain_bundle` attribute the macro always passes — the chip bundle's `--toolchain-prefix`
(a monitor without a bundle omits it; only test stand-ins are created without one). The
`esp_idf_firmware` macro creates `<name>.flash` and `<name>.monitor` for every firmware; both
rules read only `EspIdfFirmwareInfo` and never rebuild or inspect the firmware path. Tests: the
root `sh_test`s `flash_dry_run_test` and `monitor_help_test` on a fake firmware (the shared check
`tests/checks/flash_dry_run.sh`, used by the example too, asserts the exact command — chip,
offsets, file order, pass-through, `--dry-run` removed) and the example test
`hello_esp32_src_flash_dry_run_test` through the macro on a real build. CI has no serial device,
so the proof stops at the command line and the monitor start; a real-device flash check is
recorded as `docs/todo/2026-12-19-esp-idf-real-device-flash-check.md` (the stack settled "no V4
nodes"). The branch sat on `pr-3-esp-idf` instead of its GitHub base `pr-4-esp-idf` by supervisor
decision while n4 was still being implemented (n4's fake-firmware test blobs vendored here
byte-identically); the cascade has since restored the order — at n4's green and wrap
(`origin/pr-4-esp-idf` `acd2018`) this branch was rebased onto it, the vendored blobs resolving
add/add with n4's identical copies, keeping n4's QEMU targets and this PR's flash/monitor targets
side by side.

**Verification:** `buildifier` clean on the changed Starlark files; `bazel --nohome_rc build //...`
green; `bazel --nohome_rc test //esp_idf/...` green (7/7, the two new tests included);
`BAZEL_STARTUP_OPTS=--nohome_rc tests/run_examples.sh hello_esp32` green (6/6, all three modes) —
V1 fail→pass on the red step's 3 recorded failures.

No new deferred answers were recorded by this change. One open TODO this PR added, decided at wrap
without review: the real-device flash check stays as recorded debt (needs hardware CI cannot
provide).
