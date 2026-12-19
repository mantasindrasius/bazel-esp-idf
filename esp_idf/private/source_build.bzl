"""The source path: ESP-IDF's own CMake build, run by rules_foreign_cc, and its outputs as EspIdfFirmwareInfo."""

load(":providers.bzl", "EspIdfFirmwareInfo")

def esp_idf_source_build(name, project, chip, toolchain_bundle, **kwargs):
    """The ESP-IDF build of `project` for `chip`.

    TODO(pr-3): implement — rules_foreign_cc cmake() in the host configuration, with the chip
    compiler of `toolchain_bundle` on PATH, no host git, ninja on PATH and the IDF environment.
    """
    native.filegroup(name = name, srcs = [], **kwargs)

_OUTPUTS = {
    "elf": "{}.elf",
    "app_bin": "{}.bin",
    "bootloader_bin": "{}.bootloader.bin",
    "partition_table_bin": "{}.partition-table.bin",
    "flash_args_json": "{}.flash_args.json",
}

def _esp_idf_firmware_info_impl(ctx):
    # TODO(pr-3): implement — take the files from the source build; empty placeholders until then.
    files = {}
    for group, pattern in _OUTPUTS.items():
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

esp_idf_firmware_info = rule(
    implementation = _esp_idf_firmware_info_impl,
    attrs = {
        "build": attr.label(doc = "The esp_idf_source_build target."),
        "chip": attr.string(mandatory = True),
        "sdkconfig": attr.label(allow_single_file = True),
        "srcs": attr.label_list(allow_files = True),
    },
    doc = "A firmware's outputs as EspIdfFirmwareInfo; output groups elf, app_bin, bootloader_bin, partition_table_bin, flash_args_json.",
)
