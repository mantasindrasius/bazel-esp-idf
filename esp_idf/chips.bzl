"""The chip table of bazel_esp_idf: one entry for each supported Espressif chip.

The table is data. A new chip is a new entry, not new rule code.
"""

# The cpu constraint of the chip's architecture; the platforms of
# esp_idf/platforms/BUILD.bazel and the cc.target declarations of MODULE.bazel use it too.
_XTENSA = Label("@platforms//cpu:xtensa")
_RISCV32 = Label("@platforms//cpu:riscv32")

# The compiler of the chip's architecture: the cc.compiler name declared in MODULE.bazel (the
# hub scopes it to bazel_esp_idf__<name> in a consumer).
_XTENSA_ESP_GCC = "xtensa_esp_gcc"
_RISCV32_ESP_GCC = "riscv32_esp_gcc"

CHIPS = {
    "esp32": struct(
        arch = "xtensa",
        gcc = _XTENSA_ESP_GCC,
        tool_prefix = "xtensa-esp32-elf-",
        cpu_constraint = _XTENSA,
        qemu_machine = "esp32",
        libs_package = "esp32-libs",
        bootloader_offset = 0x1000,
    ),
    "esp32c3": struct(
        arch = "riscv32",
        gcc = _RISCV32_ESP_GCC,
        tool_prefix = "riscv32-esp-elf-",
        cpu_constraint = _RISCV32,
        qemu_machine = "esp32c3",
        libs_package = "esp32c3-libs",
        bootloader_offset = 0x0,
    ),
    "esp32c6": struct(
        arch = "riscv32",
        gcc = _RISCV32_ESP_GCC,
        tool_prefix = "riscv32-esp-elf-",
        cpu_constraint = _RISCV32,
        qemu_machine = None,
        libs_package = "esp32c6-libs",
        bootloader_offset = 0x0,
    ),
    "esp32h2": struct(
        arch = "riscv32",
        gcc = _RISCV32_ESP_GCC,
        tool_prefix = "riscv32-esp-elf-",
        cpu_constraint = _RISCV32,
        qemu_machine = None,
        libs_package = "esp32h2-libs",
        bootloader_offset = 0x0,
    ),
}
