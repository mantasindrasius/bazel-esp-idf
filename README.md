# bazel_esp_idf

Hermetic Bazel rules for [ESP-IDF](https://github.com/espressif/esp-idf) firmware, built on the
C/C++ toolchains of [`bazel_cc_hermetic`](https://github.com/mantasindrasius/bazel-cc-hermetic).

**Status: the module builds.** The root module (`bazel_esp_idf` 0.0.0) builds and tests green with
`bazel build //... && bazel test //...`; the ESP-IDF rules themselves land across the `#esp-idf`
PR stack. The design is in
[`docs/superpowers/specs/2026-12-19-bazel-esp-idf-design.md`](docs/superpowers/specs/2026-12-19-bazel-esp-idf-design.md)
and the plan in
[`docs/superpowers/plans/2026-12-19-bazel-esp-idf-plan.md`](docs/superpowers/plans/2026-12-19-bazel-esp-idf-plan.md);
the repository layout is in [`docs/architecture.md`](docs/architecture.md).

`examples/esp_idf_legacy` is the ESP-IDF 5.5 example that moved here from `bazel_cc_hermetic`,
with its history. Run it with:

```sh
tests/run_examples.sh esp_idf_legacy
```

It resolves `bazel_cc_hermetic` from GitHub through a pinned `git_override`
(commit `c924475afcb979da43e3e6b8d22b34b04a2882f9`) in its own `examples/esp_idf_legacy/MODULE.bazel`.
