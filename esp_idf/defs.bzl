"""Public rules of bazel_esp_idf."""

load("//esp_idf/private:source_build.bzl", "esp_idf_firmware_info")

def esp_idf_firmware(name, chip, srcs, sdkconfig = None, visibility = None, tags = None):
    """ESP-IDF firmware for `chip`, built from `srcs` (the "main" component).

    With `sdkconfig` (a project sdkconfig defaults file) the firmware takes the source path: ESP-IDF
    v6.1.1's own CMake build. Generates `:<name>` (EspIdfFirmwareInfo; DefaultInfo = the .bin
    files) and `:<name>.elf`.

    TODO(pr-3): implement — toolchain bundle → project tree → sdkconfig target check → CMake build
    → EspIdfFirmwareInfo; without `sdkconfig`, fail at analysis until the prebuilt path exists.
    """
    esp_idf_firmware_info(
        name = name,
        chip = chip,
        srcs = srcs,
        sdkconfig = sdkconfig,
        visibility = visibility,
        tags = tags,
    )
    native.filegroup(
        name = name + ".elf",
        srcs = [":" + name],
        output_group = "elf",
        visibility = visibility,
        tags = tags,
    )
