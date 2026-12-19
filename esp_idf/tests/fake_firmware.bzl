"""Test helper: an EspIdfFirmwareInfo made of tiny checked-in files, for analysis and runner tests."""

load("//esp_idf:chips.bzl", "CHIPS")
load("//esp_idf/private:providers.bzl", "EspIdfFirmwareInfo")

def _fake_esp_idf_firmware_impl(ctx):
    chip = CHIPS[ctx.attr.chip]
    image = ctx.file.image
    return [
        DefaultInfo(files = depset([image])),
        EspIdfFirmwareInfo(
            chip = ctx.attr.chip,
            elf = ctx.file.elf,
            app_bin = image,
            bootloader_bin = image,
            partition_table_bin = image,
            flash_args = {
                chip.bootloader_offset: image,
                0x8000: image,
                0x10000: image,
            },
        ),
    ]

fake_esp_idf_firmware = rule(
    implementation = _fake_esp_idf_firmware_impl,
    attrs = {
        "chip": attr.string(mandatory = True, values = CHIPS.keys()),
        "elf": attr.label(allow_single_file = True, default = "//esp_idf/tests:testdata/fake.elf"),
        "image": attr.label(allow_single_file = True, default = "//esp_idf/tests:testdata/fake.bin"),
    },
    doc = "An EspIdfFirmwareInfo for `chip` whose images are one 64-byte file, at the chip's offsets.",
)
