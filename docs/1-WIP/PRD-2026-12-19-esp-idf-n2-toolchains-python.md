# Chip and host toolchains and the hermetic IDF Python - PRD

**Date**: 2026-12-19
**PRD Type**: Enhancement

## Affected Features

- **Primary Feature**: [Toolchains](../features/toolchains.md) (new) - the module declares the
  Espressif gcc toolchains for esp32, esp32c3, esp32c6, esp32h2, the zig host toolchains, and a
  hermetic Python 3.12 with the IDF requirements

## Summary

A consumer adds `bazel_dep(name = "bazel_esp_idf")` and gets the chip compilers, the host
compilers and the IDF Python. It writes no `cc` tags.

## Background

ESP-IDF needs a chip cross compiler, a host compiler for build tools, and Python with the IDF
packages. The reference (`@wix/maker-esp-idf`) uses the host Python, pip and git. This module must
use none of the host's tools (design G5, G6). `bazel_cc_hermetic` provides the compilers; today it
accepts `cc` tags only from the root module, and H1 changes that.

## Proposed Changes

### What's Changing
- `bazel_esp_idf` declares gcc `esp-15.2.0_20251204` (xtensa and riscv32) for Linux x86_64,
  Linux arm64 and macOS arm64, every archive pinned with sha256.
- One `cc.target` per chip; one platform per chip: `@bazel_esp_idf//esp_idf/platforms:<chip>`.
- zig 0.17.1 host toolchains for the 3 hosts.
- Python 3.12 from `rules_python`, IDF requirements from a hashed lock per host, binary wheels only
  (pure-Python `esptool` is the one sdist).
- `@bazel_esp_idf//esp_idf/private:idf_python` runs any IDF Python tool.
- The consumer still writes `git_override(module_name = "bazel_cc_hermetic", …)`, because
  `bazel_cc_hermetic` is not in a registry and an override only works in the root module.

### What's Staying the Same
- The legacy example keeps its own gcc 14.4 tags.
- No firmware rule yet (n3).

## Impact Analysis

### Technical Impact
- New `bazel_dep`s: `rules_python` 2.5.x, `rules_foreign_cc` 0.17.0 (both approved in the design).
- Depends on H1 in `bazel_cc_hermetic`.

### User Impact
- New: chip platforms and toolchains with no consumer setup beyond the `bazel_dep` and the
  `git_override`.
- If `rules_foreign_cc`'s `tools.explicit()` does not reach a consumer from a library module, the
  consumer repeats 6 `tools` tags; `README.md` then shows them.

## Implementation Plan
1. Pin `bazel_cc_hermetic` to H1's head; add the `cc` tags.
2. `CHIPS`, platforms.
3. Python locks and `idf_python`.
4. `rules_foreign_cc` tools; probe whether they reach the consumer.
5. `examples/toolchains` proves a consumer with no `cc` tags.

## Acceptance Criteria
- [ ] A consumer with no `cc` tags links a C binary for each of the 4 chip platforms (e_machine 94 / 243)
- [ ] `idf_python` runs `-m`, `-c` and script forms with the locked packages
- [ ] Every lock is fully hashed and the same on the 3 hosts
- [ ] Tests passing for [Toolchains](../features/toolchains.md)

## References

### Affected Features (Complete List)
- [Toolchains](../features/toolchains.md) - new

### Related Documentation
- Design §7.1–§7.3: [2026-12-19-bazel-esp-idf-design.md](../superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
- H1 (`mantasindrasius/bazel-cc-hermetic`): `feat(cc): cc tags from non-root modules, scoped per module, with cc.exclude_module`
