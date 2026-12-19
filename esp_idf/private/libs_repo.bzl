"""esp_idf_libs_repo: an arduino-esp32 `<chip>-libs` package with a BUILD file generated from its flags."""

load("//esp_idf:chips.bzl", "CHIPS")
load(":libs_build.bzl", "FLAG_FILES", "flag_values", "libs_build_content")

_TEMPLATE = Label("//esp_idf/private:libs.BUILD.tpl")

def _config_value(sdkconfig, name):
    """The string value of `name` in the sdkconfig: CONFIG_X="value"."""
    marker = name + '="'
    start = sdkconfig.find(marker)
    if start < 0:
        fail("esp_idf_libs_repo: the sdkconfig has no " + name)
    rest = sdkconfig[start + len(marker):]
    return rest[:rest.index('"')]

def _esp_idf_libs_repo_impl(rctx):
    chip = rctx.attr.chip
    rctx.download_and_extract(
        sha256 = rctx.attr.sha256,
        strip_prefix = CHIPS[chip].libs_package,
        url = rctx.attr.url,
    )

    flags = {}
    for name in FLAG_FILES:
        flags[name] = rctx.read("flags/" + name).strip()

    # What the package ships: the include directories flags/includes names, and the archive of
    # every -l name of flags/ld_libs (lib/, then ld/ — the bt, phy and rtc archives live there).
    # Names with no archive stay -l<name>: the toolchain's own libraries.
    inc_dirs = flag_values(flags["includes"].split(" "), "-iwithprefixbefore")
    shipped_includes = [d for d in inc_dirs if rctx.path("include/" + d).exists]

    lib_names = [t[2:] for t in flags["ld_libs"].split(" ") if t.startswith("-l")]
    shipped_archives = {}
    for n in lib_names:
        if n in shipped_archives:
            continue
        for candidate in ("lib/lib" + n + ".a", "ld/lib" + n + ".a"):
            if rctx.path(candidate).exists:
                shipped_archives[n] = candidate
                break

    # The esptool flash settings the package's sdkconfig selects — its string values
    # (CONFIG_ESPTOOLPY_FLASHMODE="dio", FLASHFREQ, FLASHSIZE; the =y choice lines of the same
    # menu disagree with the strings in these packages, and the strings are what its variants
    # ship: every package carries both <mode>_qspi dirs and bootloaders for each mode). They pick
    # the flash-mode variant (its libspi_flash.a and include/sdkconfig.h) and the shipped
    # bootloader ELF; the same values go into the app image header (esptool elf2image).
    sdkconfig = rctx.read("sdkconfig")
    mode = _config_value(sdkconfig, "CONFIG_ESPTOOLPY_FLASHMODE")
    freq = _config_value(sdkconfig, "CONFIG_ESPTOOLPY_FLASHFREQ")
    size = _config_value(sdkconfig, "CONFIG_ESPTOOLPY_FLASHSIZE")
    if mode not in ("qio", "qout", "dio", "dout"):
        fail("esp_idf_libs_repo: the sdkconfig of {} names an unknown flash mode '{}'".format(chip, mode))
    variant = mode + "_qspi"
    if not rctx.path(variant).exists:
        fail("esp_idf_libs_repo: the sdkconfig of {} selects flash mode {}, but the package ships no {}".format(
            chip,
            mode,
            variant,
        ))

    # The spi_flash archive of the selected variant (the package ships no plain libspi_flash.a)
    # and the bootloader ELF for its mode and frequency.
    shipped_archives["spi_flash"] = variant + "/libspi_flash.a"
    bootloader_elf = "bin/bootloader_{}_{}.elf".format(mode.lower(), freq.lower())
    if not rctx.path(bootloader_elf).exists:
        fail("esp_idf_libs_repo: the package of {} ships no {} for flash mode {} at {}".format(
            chip,
            bootloader_elf,
            mode,
            freq,
        ))

    content = libs_build_content(
        chip,
        flags,
        shipped_archives = shipped_archives,
        shipped_includes = shipped_includes,
        flash = struct(
            bootloader_elf = bootloader_elf,
            freq = freq.lower(),
            mode = mode.lower(),
            size = size,
        ),
    )
    rctx.file("BUILD.bazel", rctx.read(_TEMPLATE).replace("{CONTENT}", content))

esp_idf_libs_repo = repository_rule(
    implementation = _esp_idf_libs_repo_impl,
    attrs = {
        "chip": attr.string(mandatory = True),
        "sha256": attr.string(mandatory = True),
        "url": attr.string(mandatory = True),
    },
    doc = "The arduino-esp32 `<chip>-libs` package (prebuilt ESP-IDF archives, headers, linker scripts).",
)
