"""Providers of bazel_esp_idf."""

EspIdfFirmwareInfo = provider(
    doc = "A built ESP-IDF firmware. The flash, monitor, QEMU and parity targets read only this.",
    fields = {
        "chip": "str: the chip, a key of CHIPS (esp_idf/chips.bzl)",
        "elf": "File: the application ELF",
        "app_bin": "File: the application image",
        "bootloader_bin": "File: the second-stage bootloader image",
        "partition_table_bin": "File: the partition table image",
        "flash_args": "dict[int, File]: flash offset → the image written there",
    },
)

EspIdfToolchainBundleInfo = provider(
    doc = "The chip compiler, resolved for the chip's platform, for an action that runs in the host configuration.",
    fields = {
        "bin_dir": "str: the exec-root-relative directory of the compiler's binaries, for PATH",
        "tool_prefix": "str: the compiler's tool prefix, for example xtensa-esp32-elf-",
    },
)
