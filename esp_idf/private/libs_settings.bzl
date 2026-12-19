"""The esptool flash settings of an arduino-esp32 `<chip>-libs` package, from its sdkconfig.

The generated BUILD file of each `@esp_idf_libs_<chip>` repo defines a `settings` target with the
values the package's sdkconfig selects (`CONFIG_ESPTOOLPY_FLASHMODE_*`,
`CONFIG_ESPTOOLPY_FLASHFREQ_*`, `CONFIG_ESPTOOLPY_FLASHSIZE_*`). The prebuilt firmware writes
them into the app image header with `esptool elf2image` — the same values the package's own
lib-builder used.
"""

EspIdfLibsSettingsInfo = provider(
    doc = "The flash settings of a `<chip>-libs` package.",
    fields = {
        "chip": "str: the chip, a key of CHIPS",
        "flash_freq": "str: the esptool flash frequency (80m, 64m, ...)",
        "flash_mode": "str: the esptool flash mode (qio, qout, dio, dout)",
        "flash_size": "str: the esptool flash size (4MB, ...)",
    },
)

def _esp_idf_libs_settings_impl(ctx):
    return [EspIdfLibsSettingsInfo(
        chip = ctx.attr.chip,
        flash_freq = ctx.attr.flash_freq,
        flash_mode = ctx.attr.flash_mode,
        flash_size = ctx.attr.flash_size,
    )]

esp_idf_libs_settings = rule(
    implementation = _esp_idf_libs_settings_impl,
    attrs = {
        "chip": attr.string(mandatory = True, doc = "A key of CHIPS."),
        "flash_freq": attr.string(mandatory = True, doc = "The esptool flash frequency."),
        "flash_mode": attr.string(mandatory = True, doc = "The esptool flash mode."),
        "flash_size": attr.string(mandatory = True, doc = "The esptool flash size."),
    },
    doc = "The flash settings a `<chip>-libs` package's sdkconfig selects.",
)
