# 2026-12-20 — macOS arm64: the QEMU source build under zig's darwin libc

**Category:** Deferred scope
**Source:** `docs/1-WIP/2026-12-19-esp-idf-n10-parity-matrix.md` (PR #11, stack `#esp-idf` node 10/10)
**Touches:** `esp_idf/qemu/build_deps.sh`, `esp_idf/qemu/build_qemu.sh`, `esp_idf/qemu/build.bzl`, `esp_idf/private/source_build.bzl` (the PATH shim), `.github/workflows/ci.yml` (re-adding `macos-latest` to the `root` and `example` matrices), `.github/workflows/parity.yml`
**Consent:** "Developer, 2026-12-20: Linux now, macOS follow-up — #11 ships Linux x86_64 + Linux arm64; macOS arm64 moves to a follow-up PR that keeps the shim work and continues without a round cap."
**Status:** Open

## What is left

The QEMU source build (`esp_idf/qemu:qemu_deps`, then `:qemu`) on the macOS arm64 GitHub
runner (`macos-latest`) does not yet complete: glib — the last dependency in the chain —
still fails in its gio module under zig's bundled darwin libc. The work is a sequence of
config-probe/header gaps of glib (and its configure-based deps) under that libc, each found
by one CI round:

1. ~~glib's `getxattr` probe~~ — fixed: glib is configured with `-Dxattr=false` (zig's macOS
   libc ships `sys/attr.h` but not Apple's `sys/xattr.h`).
2. ~~zig cc rejecting `-single_module`~~ — fixed: the `cc` wrapper in `build_deps.sh` drops
   `-single_module` / `-Wl,-single_module` (zig's lld is the only linker and links
   single-module by default); libgpg-error/libgcrypt's configure probes then pass.
3. ~~`arpa/nameser.h` missing~~ — fixed: the shim dir in `build_deps.sh` extracts glib's own
   `__BIONIC__` definitions block (`GETSHORT`/`GETLONG`, `HEADER`, the `ns_type` enum,
   `C_IN`) from `gio/gthreadedresolver.c` into `arpa/nameser.h`.
4. ~~`res_query()` undeclared~~ — fixed: the shim's `resolv.h` declares `res_query`,
   `res_search`, `dn_comp`, `dn_expand` with Apple's signatures (the symbols are in zig's
   `libSystem.tbd`, libresolv re-export).
5. ~~`HAVE_CARBON`/`HAVE_COCOA` set by meson's objc probe~~ — fixed: both are force-disabled
   after the probes (the objc probe sees the runner's macOS SDK, zig cc's C compiles do not;
   `gunicollate.c`'s CoreServices include and gio's Cocoa sources would not compile).
6. **Open — the current blocker:** `gio/gunixmounts.c` errors with "No
   `_g_get_unix_mounts()` implementation for system" (and the same for
   `g_get_mount_table()`): glib's mount-table implementation selection depends on
   `HAVE_SYS_MOUNT_H` / `getfsstat`-style probes that do not resolve under zig's darwin
   libc. The next fix is the mount-table probe set (macOS uses `getfsstat(2)` via
   `sys/mount.h`; check whether zig's libc ships the header and what the probe needs).
7. Beyond glib: QEMU's own configure/meson (`build_qemu.sh`) has not run yet on the runner —
   further gaps may surface there.

Also already done and kept (do not redo): the hermetic objdump for rules_foreign_cc's/ldgen's
archive inspection — the PATH shim of `esp_idf/private/source_build.bzl` symlinks the chip
toolchain's own `objdump` (through the `esp_idf_toolchain_bundle` Label), so `CMAKE_OBJDUMP`
never resolves to `/usr/bin/objdump` (which reads no xtensa ELF on macOS). And the
`CMAKE_BUILD_TYPE` wipe in `esp_idf/private/source_build.bzl` (parity, not macOS-specific).

The shim work to continue from is on branch `pr-10-esp-idf`, commits `131d1a7..ade5e9a`
(plus the follow-up commits on top of `ade5e9a` that removed macOS from this PR's CI
matrices — restore `macos-latest` in the `root` and `example` matrices of `.github/workflows/ci.yml`
from this branch).

## Why it could not be done now

Every gap is a config probe of glib (or of its autotools dependencies) against zig's bundled
darwin libc — headers and feature tests that the Apple SDK would answer but the bundled libc
does not ship (`sys/xattr.h`, `arpa/nameser.h`, `resolv.h`, the mount-table probes). The gaps
cannot be reproduced on Linux (the Linux hosts build the same code green), so each one costs a
full CI round on `macos-latest`; #11 hit its 5-round cap with glib still mid-build. All routes
around it were wrong for #11: dropping the runner (loses the 3-host claim silently — refused
until the developer chose it), building against the runner's macOS SDK (host headers, breaks
the hermeticity rule without an explicit exception), or stubbing glib's probe results (weakens
what the build proves). The developer chose the follow-up.

## What was done instead

#11 ships Linux x86_64 and Linux arm64 only: `ci.yml`'s `root` and `example` matrices are
`[ubuntu-latest, ubuntu-24.04-arm]`, `parity.yml` builds and compares on Linux x86_64 (its
images are byte-identical to idf.py's — runs 50594364958 and 50615075037). The macOS shim work
stays on the branch inside `esp_idf/qemu/build_deps.sh` (darwin-gated, so it does not run on
Linux) and `esp_idf/private/source_build.bzl` (the objdump shim and the `CMAKE_BUILD_TYPE`
wipe, both host-independent); the Linux outputs are unchanged and the parity proof stands.

## When it becomes possible

Any time — the follow-up PR needs no predecessor; it restores `macos-latest` in the two
matrices, re-adds the `macos-latest` leg of the Bazelisk pin (asset `bazelisk-darwin-arm64`,
sha256 `c3e737c6728970d967a9b0a06d1314fe1b829224f13ffc2360b9b97dae8db0d8`, in the same
`case` blocks of `ci.yml`), and continues from blocker 6 above with no round cap.
