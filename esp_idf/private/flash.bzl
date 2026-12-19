"""esp_idf_flash and esp_idf_monitor: `bazel run` targets that write a firmware to a board and read its UART."""

load(":providers.bzl", "EspIdfFirmwareInfo")

def _stub_launcher(ctx, what):
    # TODO(pr-5): implement — a launcher that runs idf_python with esptool (flash) or esp_idf_monitor
    # (monitor) and the firmware's files; `--dry-run` prints the esptool command and runs nothing.
    _ = ctx.attr.firmware[EspIdfFirmwareInfo]
    launcher = ctx.actions.declare_file(ctx.label.name + ".sh")
    ctx.actions.write(
        launcher,
        "#!/bin/sh\necho '%s: not implemented (TODO(pr-5))' >&2\nexit 1\n" % what,
        is_executable = True,
    )
    return [DefaultInfo(executable = launcher)]

def _esp_idf_flash_impl(ctx):
    return _stub_launcher(ctx, "esp_idf_flash")

def _esp_idf_monitor_impl(ctx):
    return _stub_launcher(ctx, "esp_idf_monitor")

esp_idf_flash = rule(
    implementation = _esp_idf_flash_impl,
    attrs = {"firmware": attr.label(mandatory = True, providers = [EspIdfFirmwareInfo])},
    executable = True,
    doc = """`bazel run :<name> -- -p <port>` writes `firmware` with esptool write-flash at its flash_args
offsets. `--dry-run` prints the command and runs nothing. Other arguments go to esptool.""",
)

esp_idf_monitor = rule(
    implementation = _esp_idf_monitor_impl,
    attrs = {"firmware": attr.label(mandatory = True, providers = [EspIdfFirmwareInfo])},
    executable = True,
    doc = "`bazel run :<name> -- -p <port>` runs esp_idf_monitor on the firmware's ELF with the chip's toolchain prefix.",
)
