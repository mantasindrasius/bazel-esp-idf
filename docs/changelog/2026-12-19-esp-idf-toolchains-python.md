# Chip and host toolchains and the hermetic IDF Python, declared by the module

**Date:** 2026-12-19
**Feature:** Toolchains

`bazel_esp_idf` now declares its toolchains in its own `MODULE.bazel`, so a consumer gets them
with one `bazel_dep` and no `cc` tags of its own: the Espressif gcc cross-compilers
(`esp-15.2.0_20251204`, the ESP-IDF v6.1.1 toolchain, xtensa and riscv32, every archive pinned
with `sha256`), one freestanding `cc.target` per chip (esp32, esp32c3, esp32c6, esp32h2), one
platform per chip (`@bazel_esp_idf//esp_idf/platforms:<chip>`), the zig 0.17.1 host toolchains
for the three hosts, a hermetic Python 3.12 with the IDF v6.1.1 requirements behind one fully
hashed lock per host, and the `@bazel_esp_idf//esp_idf/private:idf_python` launcher every IDF
Python tool runs through. The chip table `CHIPS` (`esp_idf/chips.bzl`) is the one place per-chip
data lives. A consumer still repeats the `git_override` for `bazel_cc_hermetic` (it is not in a
registry and an override works in the root module only), repeats the `rules_foreign_cc` `tools`
tags (a non-root tools tag never registers a toolchain), and registers the cc hub from its root
for host/exec builds — the consumer setup is in `README.md` and
`docs/features/toolchains.md`. `examples/toolchains` proves the surface: a consumer with no
`cc` tags links a plain-C binary for each of the four chip platforms (ELF-machine tests, green
in `test //...` and `test -c opt //...`). Root tests cover `CHIPS`, the `idf_python` call forms
and offline lock integrity; `esp_idf/python/update_locks.sh --check` runs as a CI step.
