# Components, managed components and custom partition tables

**Date:** 2026-12-19
**Feature:** Components

`bazel_esp_idf` firmware can now be more than one `main` component. The new
`esp_idf_component` rule declares a local component — sources, public headers, include
directories and IDF `requires` — that both build paths use: the source path renders it as an
IDF component directory with a generated `idf_component_register`, the prebuilt path compiles
its sources into the app and links its headers through a `cc_library`.

Registry components from the IDF Component Registry are pinned by a `dependencies.lock`
through the `esp_idf.components` module-extension tag, which exposes one
`@idf_components//<namespace>__<name>` target per locked component. Every download is pinned
twice — the registry's API record is cross-checked against the lock's `component_hash`, and
the archive bytes against the `sha256` the tag records — so no build action ever downloads and
nothing is ever silently fetched. The lock is refreshed with
`bazel run @bazel_esp_idf//esp_idf:update_components`, which runs the hermetic IDF Component
Manager; managed components work on the source path only, and a firmware without `sdkconfig`
that names them fails at analysis with a message that says to add an `sdkconfig`.

A custom partition table works on both paths: the `partitions` attribute of
`esp_idf_firmware` takes a CSV, which the source path wires through
`CONFIG_PARTITION_TABLE_CUSTOM` and the prebuilt path renders with `gen_esp32part` — either
way the table lands at `0x8000` in `flash_args`.

The working example is `examples/components`: a local `blink_led` component on both paths, the
managed `espressif/led_strip` 3.1.1 on the source path, a custom `partitions.csv` with a 2 MB
factory app, and a QEMU boot test on esp32.
