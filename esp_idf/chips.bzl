"""The chip table of bazel_esp_idf: one entry for each supported Espressif chip.

The table is data. A new chip is a new entry, not new rule code.
"""

# TODO(pr-2): implement — the fields below are typed placeholders until the chip toolchains land.
_PLACEHOLDER = struct(
    arch = "",
    gcc = "",
    tool_prefix = "",
    cpu_constraint = None,
    qemu_machine = None,
    libs_package = "",
    bootloader_offset = -1,
)

CHIPS = {
    "esp32": _PLACEHOLDER,
    "esp32c3": _PLACEHOLDER,
    "esp32c6": _PLACEHOLDER,
    "esp32h2": _PLACEHOLDER,
}
