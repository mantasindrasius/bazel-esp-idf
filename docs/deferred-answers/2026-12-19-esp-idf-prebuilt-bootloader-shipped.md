# 2026-12-19 — The 4.0.0 libs packages ship bootloaders after all: use them instead of building the bootloader from `@esp_idf_src`?

**Kind:** Technical
**Source:** `docs/1-WIP/2026-12-19-esp-idf-n6-prebuilt-path.md` (PR #7, stack `#esp-idf` node 6/10)
**Asked by:** `/green` Green row — implementer run, `#yolo`
**Touches:** `esp_idf/private/prebuilt_build.bzl`, `esp_idf/private/libs_repo.bzl`, `esp_idf/extensions.bzl`
**Status:** Awaiting review
**Decision:** use the package's shipped bootloader, converted with the chip toolchain's objcopy — supersedes the source-build pick of `docs/deferred-answers/2026-12-19-esp-idf-prebuilt-bootloader-source.md` for this node

## Question

Milestone 4 and the earlier deferred answer
(`docs/deferred-answers/2026-12-19-esp-idf-prebuilt-bootloader-source.md`, pick a) build the
bootloader from `@esp_idf_src`'s subproject) both rest on one premise: *the
`<chip>-libs-4.0.0.zip` packages ship no bootloader binary or ELF*. Green re-verified the premise
against all four packages (each downloaded and sha256-pinned for Milestone 3) and it is **wrong
for every chip**:

```
esp32-libs-4.0.0.zip   bin/bootloader_{dio,qio}_{40m,80m}.elf
esp32c3-libs-4.0.0.zip bin/bootloader_{dio,qio}_{40m,80m}.elf
esp32c6-libs-4.0.0.zip bin/bootloader_{dio,qio}_{40m,80m}.elf
esp32h2-libs-4.0.0.zip bin/bootloader_{dio,qio}_{16m,64m}.elf
```

Every package also ships **both** flash-mode variants (`dio_qspi/`, `qio_qspi/`, each with
`libspi_flash.a` and `include/sdkconfig.h`) — the earlier spike recorded only `qio_qspi` on
esp32c6. The mode, frequency and size to select come from the package's own `sdkconfig`
(`CONFIG_ESPTOOLPY_FLASHMODE_QIO=y`, `CONFIG_ESPTOOLPY_FLASHFREQ_80M=y`,
`CONFIG_ESPTOOLPY_FLASHSIZE_4MB=y` on esp32/c3/c6; qio/64m on esp32h2).

## Options as asked

| | Option | Consequence |
|---|---|---|
| a) **(picked)** | Take `bin/bootloader_<mode>_<freq>.elf` from the package — the same pinned archive — and turn it into `bootloader.bin` with `esptool elf2image` (the same image step as the app) | No new archive, no build machinery, and the bootloader bytes come from the same pinned artifact as the libraries. The mode/frequency selection follows the package's `sdkconfig`, the same signal that picks the `qio_qspi` variant |
| b) | Keep the recorded pick: build `@esp_idf_src`'s bootloader subproject with the source-path CMake machinery and the package's `sdkconfig` | One cached CMake action per chip and a new project-tree rule — machinery whose only purpose was to replace a file the packages ship. Its output would be an equivalent bootloader built from the same IDF source and sdkconfig |

**Asker's pick:** a) — the premise of the earlier answer is void, and the shipped ELF is the
same pinned artifact with none of the build cost. The earlier record
(`2026-12-19-esp-idf-prebuilt-bootloader-source.md`) stays as the history of the decision it made
under the wrong premise; this record supersedes it for the bootloader source.

## What was built on it

- Green Milestone 4: the `:bootloader_elf` target of each `@esp_idf_libs_<chip>` repo points at
  the selected `bin/bootloader_<mode>_<freq>.elf`; `esp_idf/private/prebuilt_build.bzl` turns it
  into `bootloader_bin` with `esptool elf2image`, the same image step as the app. (The first cut
  of this record said `objcopy -O binary`, IDF's recipe for the bootloaders *its own builds*
  produce; the shipped ELF is IRAM-resident — its program headers carry no flash LMAs — so a raw
  objcopy spans the RAM addresses and produces a 594 KB file that overlaps the partition table.
  `esptool elf2image` of the same ELF produces the 0xE9 image format the ROM loader and QEMU
  expect, the format the source path's IDF-built `bootloader.bin` has too.)
- The repos also select the `qio_qspi` variant (`libspi_flash.a`, `include/sdkconfig.h`) and the
  esptool `elf2image` flash mode/frequency/size from the same `sdkconfig` lines.

## To override

- b): build the subproject from `@esp_idf_src` per
  `docs/deferred-answers/2026-12-19-esp-idf-prebuilt-bootloader-source.md` a) and point
  `bootloader_bin` at its output; the selection logic of the shipped ELF becomes dead and is
  removed.
