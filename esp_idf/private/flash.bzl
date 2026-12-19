"""esp_idf_flash and esp_idf_monitor: `bazel run` targets that write a firmware to a board and read its UART.

Both rules read only `EspIdfFirmwareInfo` (and, for the monitor, the chip's toolchain bundle); they
never rebuild or inspect the firmware path (prebuilt or source). The launchers run the hermetic
`//esp_idf/private:idf_python` from runfiles — never a host Python — with the `esptool` and
`esp_idf_monitor` modules of the `idf_pip` lock.
"""

load(":providers.bzl", "EspIdfFirmwareInfo", "EspIdfToolchainBundleInfo")

_IDF_PYTHON = Label("//esp_idf/private:idf_python")
_FLASH_TEMPLATE = Label("//esp_idf/private:flash.sh.tpl")
_MONITOR_TEMPLATE = Label("//esp_idf/private:monitor.sh.tpl")

def _runfiles_path(ctx, f):
    """The path of `f` under the launcher's runfiles root."""
    if f.owner and f.owner.workspace_name:
        # A file of another repository: its short path is "../<repo name>/<path within the repo>"
        # and runfiles expose the repository at <repo name>/.
        return f.short_path[len("../"):]
    return "%s/%s" % (ctx.workspace_name, f.short_path)

def _runfiles_dir(ctx, exec_dir):
    """The runfiles-root-relative form of an exec-root-relative directory."""
    if exec_dir.startswith("external/"):
        return exec_dir[len("external/"):]
    return "%s/%s" % (ctx.workspace_name, exec_dir)

def _emit_launcher(ctx, template, substitutions, files, runfiles_of):
    launcher = ctx.actions.declare_file(ctx.label.name + ".sh")
    ctx.actions.expand_template(
        template = template,
        output = launcher,
        substitutions = substitutions,
        is_executable = True,
    )
    runfiles = ctx.runfiles(files = [launcher] + files)
    for target in runfiles_of:
        runfiles = runfiles.merge(target[DefaultInfo].default_runfiles)
    return [DefaultInfo(
        executable = launcher,
        files = depset([launcher]),
        runfiles = runfiles,
    )]

def _esp_idf_flash_impl(ctx):
    fw = ctx.attr.firmware[EspIdfFirmwareInfo]
    if not fw.flash_args:
        fail("esp_idf_flash: the firmware '%s' has an empty flash_args; nothing to write" % ctx.attr.firmware.label)

    # esptool's fixed arguments: chip, write-flash, then offset → image in ascending offset order.
    fixed = ["--chip", fw.chip, "write-flash"]
    for offset in sorted(fw.flash_args.keys()):
        fixed.append("0x%x" % offset)
        fixed.append('"$runfiles/%s"' % _runfiles_path(ctx, fw.flash_args[offset]))

    return _emit_launcher(
        ctx,
        template = ctx.attr._flash_template[DefaultInfo].files.to_list()[0],
        substitutions = {
            "{PYTHON}": _runfiles_path(ctx, ctx.attr._python[DefaultInfo].files_to_run.executable),
            "{ESPTOOL_ARGS}": " ".join(fixed),
        },
        files = list(fw.flash_args.values()),
        runfiles_of = [ctx.attr._python],
    )

def _esp_idf_monitor_impl(ctx):
    fw = ctx.attr.firmware[EspIdfFirmwareInfo]
    files = [fw.elf]
    runfiles_of = [ctx.attr._python]
    toolchain_prefix = ""
    if ctx.attr.toolchain_bundle:
        bundle = ctx.attr.toolchain_bundle[EspIdfToolchainBundleInfo]
        toolchain_prefix = '"$runfiles/%s%s"' % (_runfiles_dir(ctx, bundle.bin_dir), bundle.tool_prefix)
        runfiles_of.append(ctx.attr.toolchain_bundle)
        files.extend(ctx.attr.toolchain_bundle[DefaultInfo].files.to_list())

    return _emit_launcher(
        ctx,
        template = ctx.attr._monitor_template[DefaultInfo].files.to_list()[0],
        substitutions = {
            "{PYTHON}": _runfiles_path(ctx, ctx.attr._python[DefaultInfo].files_to_run.executable),
            "{ELF}": _runfiles_path(ctx, fw.elf),
            "{TOOLCHAIN_PREFIX}": toolchain_prefix,
        },
        files = files,
        runfiles_of = runfiles_of,
    )

_COMMON_DOCS = """Extra arguments pass through to the tool: `bazel run :<name> -- -p /dev/ttyUSB0`.
"""

esp_idf_flash = rule(
    implementation = _esp_idf_flash_impl,
    attrs = {
        "firmware": attr.label(mandatory = True, providers = [EspIdfFirmwareInfo]),
        "_flash_template": attr.label(default = _FLASH_TEMPLATE, allow_single_file = True),
        "_python": attr.label(default = _IDF_PYTHON),
    },
    executable = True,
    doc = """`bazel run :<name> -- <esptool arguments…>` writes `firmware` with the hermetic esptool,
one `write-flash <offset> <image>` pair per entry of the firmware's `flash_args`, in ascending
offset order. `--dry-run` prints the esptool command line and runs nothing. """ + _COMMON_DOCS,
)

esp_idf_monitor = rule(
    implementation = _esp_idf_monitor_impl,
    attrs = {
        "firmware": attr.label(mandatory = True, providers = [EspIdfFirmwareInfo]),
        "toolchain_bundle": attr.label(providers = [EspIdfToolchainBundleInfo]),
        "_monitor_template": attr.label(default = _MONITOR_TEMPLATE, allow_single_file = True),
        "_python": attr.label(default = _IDF_PYTHON),
    },
    executable = True,
    doc = """`bazel run :<name> -- <esp_idf-monitor arguments…>` opens the serial monitor on
`firmware`'s ELF, decoding addresses with the chip's toolchain prefix. Without `toolchain_bundle`
(test stand-ins only) the prefix is omitted and esp_idf_monitor needs the toolchain on `PATH`.
""" + _COMMON_DOCS,
)
