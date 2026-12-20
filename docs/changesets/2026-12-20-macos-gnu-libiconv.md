# macOS QEMU: GNU libiconv from source instead of the system iconv

**Date:** 2026-12-20
**Type:** Infra
**Files:** `MODULE.bazel`, `esp_idf/qemu/BUILD.bazel`, `esp_idf/qemu/build.bzl`, `esp_idf/qemu/build_deps.sh`, `esp_idf/qemu/build_qemu.sh`, `esp_idf/qemu/sources.bzl`, `esp_idf/private/source_build.bzl`

A follow-up to PR #13 after its wrap (`docs/changesets/2026-12-20-macos-arm64-ci.md`), by the
developer's decision at review.

On macOS the QEMU binaries had linked the system's `/usr/lib/libiconv.2.dylib` through a
`libiconv.tbd` text stub. That runtime library outside libSystem is now gone. GNU libiconv 1.19.1
(sha256 pinned, three GNU mirrors) is built static into the dependency prefix, and `otool -L` on
`qemu-system-xtensa` shows only `libSystem.B.dylib`.

`qemu_deps` takes the source through a `select` on `@platforms//os:macos`, so Linux hosts never
fetch it and glib keeps glibc's iconv there. glib's `dependency('iconv')` finds the archive
because GNU's `iconv.h` renames `iconv_open` to `libiconv_open`: meson's builtin check fails
against libSystem, and its library check takes `include/iconv.h` and `lib/libiconv.a`.

`esp_idf/private/source_build.bzl` got buildifier 10.3.0's formatting (a trailing comma). The
wrap had not checked it, because the local buildifier binary hung.
