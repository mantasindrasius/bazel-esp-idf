"""esp_idf_qemu_test: boots a firmware in Espressif QEMU and checks its UART output."""

load(":providers.bzl", "EspIdfFirmwareInfo")

def _esp_idf_qemu_test_impl(ctx):
    # TODO(pr-4): implement — fail at analysis when CHIPS[chip].qemu_machine is None (the message
    # names the chip); else run qemu_runner.py through idf_python with the chip's QEMU binary and
    # machine, the firmware's flash_args, `expect` and `timeout_s`.
    _ = ctx.attr.firmware[EspIdfFirmwareInfo]
    script = ctx.actions.declare_file(ctx.label.name + ".sh")
    ctx.actions.write(
        script,
        "#!/bin/sh\necho 'esp_idf_qemu_test: not implemented (TODO(pr-4))'\nexit 1\n",
        is_executable = True,
    )
    return [DefaultInfo(executable = script)]

esp_idf_qemu_test = rule(
    implementation = _esp_idf_qemu_test_impl,
    attrs = {
        "expect": attr.string_list(mandatory = True, doc = "Texts that must appear on the UART, in this order."),
        "firmware": attr.label(mandatory = True, providers = [EspIdfFirmwareInfo]),
        "timeout_s": attr.int(default = 30, doc = "Seconds to wait for every `expect`."),
    },
    test = True,
    doc = "Boots `firmware` in Espressif QEMU; passes when every `expect` appears on the UART in order.",
)
