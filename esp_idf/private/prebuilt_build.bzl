"""The prebuilt path: the app linked against an arduino-esp32 `<chip>-libs` package, as EspIdfFirmwareInfo."""

load(":providers.bzl", "EspIdfFirmwareInfo")

def _esp_idf_prebuilt_firmware_impl(ctx):
    # TODO(pr-6): implement — the ELF from cc_binary + platform_binary on //esp_idf/platforms:<chip>,
    # the app .bin from esptool elf2image, the partition table from gen_esp32part, the bootloader
    # per the deferred answer 2026-12-19-esp-idf-prebuilt-bootloader-source.md; empty placeholders
    # until then.
    names = {
        "elf": "{}.elf",
        "app_bin": "{}.bin",
        "bootloader_bin": "{}.bootloader.bin",
        "partition_table_bin": "{}.partition-table.bin",
    }
    files = {}
    for group, pattern in names.items():
        f = ctx.actions.declare_file(pattern.format(ctx.label.name))
        ctx.actions.write(f, "")
        files[group] = f
    return [
        DefaultInfo(files = depset([files["app_bin"], files["bootloader_bin"], files["partition_table_bin"]])),
        OutputGroupInfo(**{group: depset([f]) for group, f in files.items()}),
        EspIdfFirmwareInfo(
            chip = ctx.attr.chip,
            elf = files["elf"],
            app_bin = files["app_bin"],
            bootloader_bin = files["bootloader_bin"],
            partition_table_bin = files["partition_table_bin"],
            flash_args = {},
        ),
    ]

esp_idf_prebuilt_firmware = rule(
    implementation = _esp_idf_prebuilt_firmware_impl,
    attrs = {
        "chip": attr.string(mandatory = True),
        "srcs": attr.label_list(allow_files = True),
    },
    doc = "A prebuilt-path firmware's outputs as EspIdfFirmwareInfo; output groups elf, app_bin, bootloader_bin, partition_table_bin.",
)

def esp_idf_prebuilt_build(name, chip, srcs, **kwargs):
    """The prebuilt-path firmware `name` for `chip` from `srcs`.

    TODO(pr-6): implement — the cc_binary against @esp_idf_libs_<chip>//:idf and its image steps.
    """
    esp_idf_prebuilt_firmware(name = name, chip = chip, srcs = srcs, **kwargs)
