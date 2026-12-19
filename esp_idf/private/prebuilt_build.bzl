"""The prebuilt path: the app linked against an arduino-esp32 `<chip>-libs` package, as EspIdfFirmwareInfo.

`esp_idf_firmware` without `sdkconfig` lands here (the macro's no-`sdkconfig` branch). The app is
a native `cc_binary` on the chip's platform, linked against `@esp_idf_libs_<chip>//:idf`; the
image steps turn its outputs into what `EspIdfFirmwareInfo` carries:

- the app image from the ELF (`esptool elf2image` through `idf_python`, with the flash settings
  the package's sdkconfig selects — the `settings` target of the libs repo),
- the second-stage bootloader from the package (`bin/bootloader_<mode>_<freq>.elf`, an IRAM-resident
  ELF turned into its image with `esptool elf2image` — see
  docs/deferred-answers/2026-12-19-esp-idf-prebuilt-bootloader-shipped.md),
- the partition table from IDF's default single-app table (`gen_esp32part` of `@esp_idf_src`).

Everything runs hermetically: the package from the pinned repo rule, the tools from
`idf_python` and the chip toolchain bundle.
"""

load("@bazel_cc_hermetic//cc:defs.bzl", "platform_binary")
load("@rules_cc//cc:cc_binary.bzl", "cc_binary")
load("//esp_idf:chips.bzl", "CHIPS")
load(":component.bzl", "EspIdfComponentInfo")
load(":libs_settings.bzl", "EspIdfLibsSettingsInfo")
load(":providers.bzl", "EspIdfFirmwareInfo")

# The apparent module name of bazel_esp_idf. It resolves both in this module's
# own workspace (a module may name itself) and in every consumer (the
# bazel_dep name), so the labels below are correct in both.
_SELF = "@bazel_esp_idf"

_IDF_PYTHON = Label(_SELF + "//esp_idf/private:idf_python")
_GEN_ESP32PART = Label(_SELF + "//esp_idf/private:gen_esp32part")
_PARTITION_CSV = Label("@esp_idf_src//:partitions_singleapp")

def _libs(chip):
    """The apparent name of the chip's libs repository, from this module's context."""
    return "@esp_idf_libs_" + chip

def _elf2image(ctx, name, elf, out, settings, mnemonic):
    """An esptool elf2image action: `elf` as an image with the package's flash settings."""
    ctx.actions.run(
        inputs = [elf],
        outputs = [out],
        executable = ctx.attr._idf_python[DefaultInfo].files_to_run,
        arguments = [
            "-m",
            "esptool",
            "--chip",
            ctx.attr.chip,
            "elf2image",
            "--flash-mode",
            settings.flash_mode,
            "--flash-freq",
            settings.flash_freq,
            "--flash-size",
            settings.flash_size,
            "-o",
            out.path,
            elf.path,
        ],
        mnemonic = mnemonic,
        progress_message = "esptool elf2image {} of {}".format(name, ctx.label),
    )

def _esp_idf_prebuilt_firmware_impl(ctx):
    # Review Focus 5: managed components reach only the source path; a firmware that names them
    # without an sdkconfig (the prebuilt path's signature) is refused before anything builds.
    if ctx.attr.managed_components:
        fail("esp_idf_firmware(name = '{}'): managed_components work on the source path only — " +
             "add an sdkconfig to take the source path".format(ctx.label.name))
    chip = ctx.attr.chip
    settings = ctx.attr.settings[EspIdfLibsSettingsInfo]
    elf = ctx.attr.elf[DefaultInfo].files_to_run.executable
    if elf == None:
        fail("esp_idf_prebuilt_build: {} is not an executable target".format(ctx.attr.elf.label))

    app_bin = ctx.actions.declare_file(ctx.label.name + ".bin")
    bootloader_bin = ctx.actions.declare_file(ctx.label.name + ".bootloader.bin")
    partition_table_bin = ctx.actions.declare_file(ctx.label.name + ".partition-table.bin")

    # The app image: the ELF with the flash settings of the package's sdkconfig in the header.
    _elf2image(ctx, "the app", elf, app_bin, settings, "EspElf2Image")

    # The bootloader: the package's shipped ELF as its image. The ELF is IRAM-resident (the ESP32
    # second stage runs from IRAM), so esptool's image carries its segments at their load
    # addresses — a raw objcopy would span the RAM addresses instead.
    _elf2image(ctx, "the bootloader", ctx.file.bootloader_elf, bootloader_bin, settings, "EspBootloaderImage")

    # The partition table: the firmware's own CSV, or IDF's default single-app table, through
    # IDF's own tool.
    partition_csv = ctx.file.partitions if ctx.attr.partitions else ctx.file._partition_csv
    gen_esp32part = ctx.attr._gen_esp32part[DefaultInfo].files.to_list()[0]
    ctx.actions.run(
        inputs = [partition_csv, gen_esp32part],
        outputs = [partition_table_bin],
        executable = ctx.attr._idf_python[DefaultInfo].files_to_run,
        arguments = [gen_esp32part.path, partition_csv.path, partition_table_bin.path],
        mnemonic = "EspPartitionTable",
        progress_message = "gen_esp32part partition table of {}".format(ctx.label),
    )

    return [
        DefaultInfo(files = depset([app_bin, bootloader_bin, partition_table_bin])),
        OutputGroupInfo(
            app_bin = depset([app_bin]),
            bootloader_bin = depset([bootloader_bin]),
            elf = depset([elf]),
            partition_table_bin = depset([partition_table_bin]),
        ),
        EspIdfFirmwareInfo(
            app_bin = app_bin,
            bootloader_bin = bootloader_bin,
            chip = chip,
            elf = elf,
            flash_args = {
                CHIPS[chip].bootloader_offset: bootloader_bin,
                0x8000: partition_table_bin,
                0x10000: app_bin,
            },
            partition_table_bin = partition_table_bin,
        ),
    ]

esp_idf_prebuilt_firmware = rule(
    implementation = _esp_idf_prebuilt_firmware_impl,
    attrs = {
        "bootloader_elf": attr.label(
            allow_single_file = True,
            mandatory = True,
            doc = "The libs package's bootloader ELF (its :bootloader_elf).",
        ),
        "chip": attr.string(mandatory = True, doc = "A key of CHIPS."),
        "components": attr.label_list(providers = [EspIdfComponentInfo]),
        "elf": attr.label(
            mandatory = True,
            doc = "The linked app's ELF (the platform_binary target).",
        ),
        "managed_components": attr.label_list(),
        "partitions": attr.label(allow_single_file = [".csv"]),
        "settings": attr.label(
            mandatory = True,
            providers = [EspIdfLibsSettingsInfo],
            doc = "The libs package's flash settings (its :settings).",
        ),
        "_gen_esp32part": attr.label(default = _GEN_ESP32PART),
        "_idf_python": attr.label(default = _IDF_PYTHON),
        "_partition_csv": attr.label(default = _PARTITION_CSV, allow_single_file = True),
    },
    doc = "A prebuilt-path firmware's outputs as EspIdfFirmwareInfo; output groups elf, app_bin, bootloader_bin, partition_table_bin.",
)

def esp_idf_prebuilt_build(name, chip, srcs, components = [], managed_components = [], partitions = None, visibility = None, tags = None):
    """The prebuilt-path firmware `name` for `chip` from `srcs`.

    Builds `srcs` as a native `cc_binary` on the chip's platform, linked against the
    `@esp_idf_libs_<chip>` package, and turns the ELF into the images `EspIdfFirmwareInfo`
    carries. Generates `:<name>` and, through the macro's tail, `:<name>.elf`.
    """
    if chip not in CHIPS:
        fail("esp_idf_prebuilt_build: unknown chip '{}'; the chips of bazel_esp_idf are: {}".format(
            chip,
            ", ".join(sorted(CHIPS.keys())),
        ))

    # The package's compile flags reach the app's own sources as gcc response files (@file):
    # flags/defines and flags/c_flags verbatim, quoted defines and all. A cc_library's copts do
    # not propagate to its dependents, and its `defines` cannot carry the quoted values — the
    # response file is the one channel that delivers the package's flags unchanged.
    c_flags = Label(_libs(chip) + "//:c_flags")
    defines = Label(_libs(chip) + "//:defines")

    # The components' sources compile as the app's own (they get the same response files); their
    # public headers reach the compile through each component's header-only `<name>_cc` library.
    component_srcs = []
    component_cc_deps = []
    for component in components:
        label = native.package_relative_label(component)
        component_srcs.append(label)
        component_cc_deps.append(label.relative(label.name + "_cc"))
    cc_binary(
        name = name + "_app",
        srcs = srcs + component_srcs,
        # The chip's constraints: a //... build of the consumer skips the binary (incompatible
        # with the host platform); only the platform_binary transition below builds it.
        target_compatible_with = [
            CHIPS[chip].cpu_constraint,
            Label("@platforms//os:none"),
        ],
        deps = [Label(_libs(chip) + "//:idf")] + component_cc_deps,
        # The package's linkopts pass the linker scripts with -T; a dep's linkopts cannot add
        # link inputs, so the binary declares them here.
        additional_linker_inputs = [Label(_libs(chip) + "//:ld_scripts")],
        additional_compiler_inputs = [c_flags, defines],
        copts = [
            "@$(location %s)" % c_flags,
            "@$(location %s)" % defines,
        ],
        tags = tags,
    )

    platform_binary(
        name = name + "_elf",
        binary = ":" + name + "_app",
        platform = Label("//esp_idf/platforms:" + chip),
    )

    esp_idf_prebuilt_firmware(
        name = name,
        bootloader_elf = Label(_libs(chip) + "//:bootloader_elf"),
        chip = chip,
        components = components,
        elf = ":" + name + "_elf",
        managed_components = managed_components,
        partitions = partitions,
        settings = Label(_libs(chip) + "//:settings"),
        tags = tags,
        visibility = visibility,
    )
