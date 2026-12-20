# 2026-12-19 — no check writes a firmware to a real board

**Category:** Future enhancement
**Source:** PR #6 (stack `#esp-idf` node 5/10; changeset history
`docs/changesets/2026-12-19-esp-idf-n5-flash-monitor.md`)
**Touches:** `esp_idf/private/flash.bzl`, `.github/workflows/`, `examples/hello_esp32/`
**Consent:** "Developer, 2026-12-20: defer (open-records gate of stack `#esp-idf`) — needs a self-hosted runner with a board attached."
**Status:** Open

## What is left

A check that runs `bazel run //:hello_esp32_src.flash -- -p <port>` on a real esp32 board, then
`:hello_esp32_src.monitor`, and reads `Hello from bazel_esp_idf` from the UART. It needs a
self-hosted runner with a board on USB, or a manual release checklist entry.

## Why it could not be done now

The stack has no V4 nodes (the developer's decision for `#esp-idf`): GitHub-hosted runners have no
serial device. n5 proves the command (`--dry-run`) and the monitor start (`--help`); only the
serial link itself is not tested. Routes around it: QEMU boots the same image (n4), but QEMU does
not exercise esptool's serial protocol.

## What was done instead

`//esp_idf/tests:flash_dry_run_test` and `examples/hello_esp32:hello_esp32_src_flash_dry_run_test`
check the esptool command line; `//esp_idf/tests:monitor_help_test` checks the monitor launcher.

## When it becomes possible

When a self-hosted runner with an esp32 board is available, or when the developer adds a manual
release check.
