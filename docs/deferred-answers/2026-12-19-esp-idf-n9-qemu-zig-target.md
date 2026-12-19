# 2026-12-19 — the zig -target of the QEMU dependencies build

**Kind:** Technical
**Source:** `docs/1-WIP/2026-12-19-esp-idf-n9-zigbee.md` (PR #10, stack `#esp-idf` node 9/10)
**Asked by:** `/green` row `[wf 3]` — the root module's tests (`bazel test //...`)
**Touches:** `esp_idf/qemu/build.bzl`
**Status:** Awaiting supervisor
**Decision:** a) prefer the toolchain's declared target triple — asker's pick

## Question

`//esp_idf/qemu:qemu_deps` failed on every fresh build: `zig: error: version '.2.28' in target
triple 'x86_64-unknown-linux-gnu.2.28' is invalid` (verified against the pinned zig 0.17.1:
`x86_64-linux-gnu.2.28` compiles, the `unknown`-vendor form does not). `_zig_target` reads
`target_gnu_system_name`, which bazel_cc_hermetic's generated `cc_toolchain` never sets — Bazel's
default (`x86_64-unknown-linux-gnu`) leaks in, and appending the glibc version yields the triple
zig rejects. Earlier QEMU boot tests passed on warm caches, which hid this from every green run
since the zig 0.17.1 pin. The fix touches `esp_idf/qemu/build.bzl` — n4-owned code outside this
changeset's declared rule file list. Fix it?

## Options as asked

| | Option | Consequence |
|---|---|---|
| a) **(recommended)** | prefer the toolchain's `target_system_name` (the hub sets it to the cc.target triple — exactly the zig -target) and keep the old logic as fallback | one n4 file beyond the declared list; every fresh QEMU deps build works again |
| b) | leave it; the example workspaces' warm caches still pass | CI (and any cold cache) fails the QEMU boot tests; the root `bazel test //...` — the done condition — fails |
| c) | halt the Green row and ask | the node stays blocked on a bug its changes cannot introduce or avoid |

**Asker's pick:** a) — the declared triple is the intended value; the fallback keeps every
non-hub toolchain working.

## What was built on it

- `esp_idf/qemu/build.bzl` — `_zig_target` returns `target_system_name` when it differs from
  `target_gnu_system_name`.
- `//esp_idf/qemu:qemu_deps` builds green from a cold tree (168 s); the root test suite re-run on
  top of it.

## To override

Removing the preference reverts every fresh QEMU deps build to the rejected triple; the boot
tests then fail wherever the cache does not already carry a working `qemu_deps`.
