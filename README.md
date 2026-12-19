# bazel_esp_idf

Hermetic Bazel rules for [ESP-IDF](https://github.com/espressif/esp-idf) firmware, built on the
C/C++ toolchains of [`bazel_cc_hermetic`](https://github.com/mantasindrasius/bazel-cc-hermetic).

**Status: in development.** The design is in
[`docs/superpowers/specs/2026-12-19-bazel-esp-idf-design.md`](docs/superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
and the plan in
[`docs/superpowers/plans/2026-12-19-bazel-esp-idf-plan.md`](docs/superpowers/plans/2026-12-19-bazel-esp-idf-plan.md).
The work lands as the `#esp-idf` PR stack.

`examples/esp_idf_legacy` is the ESP-IDF 5.5 example that moved here from `bazel_cc_hermetic`,
with its history.
