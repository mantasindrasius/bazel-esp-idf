# 2026-12-19 — Where does the prebuilt path get its bootloader, now that the libs packages ship none?

**Kind:** Technical
**Source:** `docs/1-WIP/2026-12-19-esp-idf-n6-prebuilt-path.md` (PR #7, stack `#esp-idf` node 6/10)
**Asked by:** `/plan-pr-stack` pass 2, n6 red step — planner, `#yolo`
**Touches:** `esp_idf/private/prebuilt_build.bzl`, `esp_idf/private/source_build.bzl`, `esp_idf/extensions.bzl`
**Status:** Awaiting review
**Decision:** a) build the IDF bootloader subproject from `@esp_idf_src` — planner's pick

## Question

The plan says the prebuilt path takes the second-stage bootloader "from the libs package". The
arduino-esp32 4.0.0 `<chip>-libs-4.0.0.zip` packages ship no bootloader: `esp32c6-libs-4.0.0.zip`
has `flags/`, `ld/`, `lib/`, `include/`, `qio_qspi/`, `sdkconfig`, `versions.txt` — no `bin/` and no
`*.elf`. `EspIdfFirmwareInfo` needs `bootloader_bin`, and `boot_test_pre` expects the line
`ESP-IDF v6.1.1 2nd stage bootloader`. Where does the bootloader come from?

## Options as asked

| | Option | Consequence |
|---|---|---|
| a) **(recommended)** | Build ESP-IDF's bootloader subproject (`components/bootloader/subproject`) from the pinned `@esp_idf_src` once per chip, with n3's source-path machinery (host-configuration CMake, the chip compiler through the toolchain bundle) and the libs package's `sdkconfig` | No new external archive. The bootloader matches IDF v6.1.1 and the package's configuration. A prebuilt firmware now runs one cached CMake action per chip, so the prebuilt path depends on n3's machinery |
| b) | Take `bootloader_<chip>.elf` from another pinned Espressif artifact (for example the arduino-esp32 core's `tools/sdk` or an esptool release) | A new external dependency, which `AGENTS.md` reserves for the developer: the Green row would halt ⛔ to ask. The bootloader's IDF version and sdkconfig could differ from the libs package's |
| c) | Take the bootloader from the source-path build of the same chip (`hello_esp32_src`'s bootloader) | Ties every prebuilt firmware to a project sdkconfig it does not have; the bootloader's flash settings would come from another project |

**Asker's pick:** a) — the only option with no new archive and one origin (the pinned IDF source)
for the bootloader, and the cost (one cached action per chip) is paid once.

## What was built on it

- `pr-6-esp-idf`, commit 2: the `TODO(pr-6)` in `esp_idf/private/prebuilt_build.bzl` names this
  record; the n6 changeset's Milestone 4 and *Bootloader source* decision say a).
- n6's Green row builds the bootloader per a); n7 and n9 boot or build prebuilt firmware on it.

## To override

- b): halt n6's Green row for the new dependency (`AGENTS.md` ASK), add the pinned archive to
  `esp_idf/extensions.bzl` and point `bootloader_bin` at it.
- c): no new files; `esp_idf_prebuilt_build` would take a `bootloader` attribute instead.
