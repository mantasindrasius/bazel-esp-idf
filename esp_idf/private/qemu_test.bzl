"""esp_idf_qemu_test: boots a firmware in Espressif QEMU and checks its UART output."""

load("//esp_idf:chips.bzl", "CHIPS")
load(":providers.bzl", "EspIdfFirmwareInfo")

_IDF_PYTHON = Label("//esp_idf/private:idf_python")
_QEMU_RUNNER = Label("//esp_idf/private:qemu_runner_src")
_QEMU_SYSTEM = {
    "xtensa": Label("//esp_idf/qemu:qemu_system_xtensa"),
    "riscv32": Label("//esp_idf/qemu:qemu_system_riscv32"),
}
_QEMU_ROMS = Label("//esp_idf/qemu:qemu_roms")

def _shell_quote(text):
    """Single-quotes `text` for the generated runner script."""
    return "'" + text.replace("'", "'\\''") + "'"

def _esp_idf_qemu_test_impl(ctx):
    firmware = ctx.attr.firmware[EspIdfFirmwareInfo]
    chip = CHIPS[firmware.chip]
    if chip.qemu_machine == None:
        fail("esp_idf_qemu_test: chip '{}' has no QEMU machine: QEMU boots " +
             "esp32 and esp32c3; esp32c6 and esp32h2 have no machine in the " +
             "Espressif QEMU fork".format(firmware.chip))
    qemu = getattr(ctx.attr, "_qemu_" + chip.arch)

    # One --flash argument per firmware image, at the offsets of the provider.
    # The paths are the images' short_paths: the firmware of a test is built in
    # the workspace of the test (the examples and the root tests alike), so its
    # images sit in the main repository's runfiles directory.
    flash_args = []
    for offset in sorted(firmware.flash_args):
        flash_args.append("--flash {}={}".format(
            offset,
            _shell_quote(firmware.flash_args[offset].short_path),
        ))

    # The chip ROMs: the runner points QEMU's BIOS search at their directory
    # (-L), so the machines find them in the test's runfiles.
    roms = ctx.attr._qemu_roms[DefaultInfo].files.to_list()
    rom_dir = roms[0].short_path.rpartition("/")[0]

    # One --expect argument per expected UART text, in the declared order.
    expect_args = []
    for text in ctx.attr.expect:
        expect_args.append("--expect " + _shell_quote(text))

    # The module's own files are expanded to their runfiles paths with
    # $(rootpath): in a consumer they live under the module's runfiles
    # directory (`../<module>/...`), not the main repository's.
    template = ("exec $(rootpath {idf_python}) $(rootpath {runner}) \\\n" +
                "  --qemu $(rootpath {qemu}) \\\n" +
                "  --rom-dir {rom_dir} \\\n" +
                "  --machine {machine} \\\n" +
                "  --timeout {timeout} \\\n" +
                "  {flash} \\\n" +
                "  {expect}").format(
        idf_python = _IDF_PYTHON,
        runner = _QEMU_RUNNER,
        qemu = qemu.label,
        rom_dir = rom_dir,
        machine = chip.qemu_machine,
        timeout = ctx.attr.timeout_s,
        flash = " \\\n  ".join(flash_args),
        expect = " \\\n  ".join(expect_args),
    )
    runner = ctx.attr._qemu_runner[DefaultInfo].files.to_list()[0]
    qemu_file = qemu[DefaultInfo].files.to_list()[0]
    script = ctx.actions.declare_file(ctx.label.name)
    ctx.actions.write(
        script,
        "#!/bin/sh\n# Boots {firmware} for {chip} in QEMU (machine {machine}) and waits for the expected UART lines.\nset -eu\n{command}\n".format(
            firmware = ctx.label,
            chip = firmware.chip,
            machine = chip.qemu_machine,
            command = ctx.expand_location(template, [
                ctx.attr._idf_python,
                ctx.attr._qemu_runner,
                qemu,
                ctx.attr._qemu_roms,
            ]),
        ),
        is_executable = True,
    )

    runfiles = ctx.runfiles(
        files = [script, runner, qemu_file] + roms +
                list(firmware.flash_args.values()),
    )
    runfiles = runfiles.merge(ctx.attr._idf_python[DefaultInfo].default_runfiles)
    runfiles = runfiles.merge(qemu[DefaultInfo].default_runfiles)
    return [DefaultInfo(
        executable = script,
        files = depset([script]),
        runfiles = runfiles,
    )]

esp_idf_qemu_test = rule(
    implementation = _esp_idf_qemu_test_impl,
    attrs = {
        "expect": attr.string_list(mandatory = True, doc = "Texts that must appear on the UART, in this order."),
        "firmware": attr.label(mandatory = True, providers = [EspIdfFirmwareInfo]),
        "timeout_s": attr.int(default = 30, doc = "Seconds to wait for every `expect`."),
        "_idf_python": attr.label(default = _IDF_PYTHON),
        "_qemu_riscv32": attr.label(default = _QEMU_SYSTEM["riscv32"]),
        "_qemu_roms": attr.label(default = _QEMU_ROMS),
        "_qemu_runner": attr.label(default = _QEMU_RUNNER),
        "_qemu_xtensa": attr.label(default = _QEMU_SYSTEM["xtensa"]),
    },
    test = True,
    doc = "Boots `firmware` in Espressif QEMU; passes when every `expect` appears on the UART in order.",
)
