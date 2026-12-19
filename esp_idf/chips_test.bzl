"""Unit tests of the chip table (esp_idf/chips.bzl)."""

load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")
load(":chips.bzl", "CHIPS")

_XTENSA = Label("@platforms//cpu:xtensa")
_RISCV32 = Label("@platforms//cpu:riscv32")

# chip: (arch, gcc archive, tool_prefix, cpu constraint, qemu machine, libs package, bootloader offset)
_EXPECTED = {
    "esp32": ("xtensa", "xtensa_esp_gcc", "xtensa-esp32-elf-", _XTENSA, "esp32", "esp32-libs", 0x1000),
    "esp32c3": ("riscv32", "riscv32_esp_gcc", "riscv32-esp-elf-", _RISCV32, "esp32c3", "esp32c3-libs", 0x0),
    "esp32c6": ("riscv32", "riscv32_esp_gcc", "riscv32-esp-elf-", _RISCV32, None, "esp32c6-libs", 0x0),
    "esp32h2": ("riscv32", "riscv32_esp_gcc", "riscv32-esp-elf-", _RISCV32, None, "esp32h2-libs", 0x0),
}

def _chips_table_impl(ctx):
    env = unittest.begin(ctx)
    asserts.equals(env, sorted(_EXPECTED.keys()), sorted(CHIPS.keys()), "the supported chips")
    for chip, want in _EXPECTED.items():
        arch, gcc, tool_prefix, cpu, qemu_machine, libs_package, bootloader_offset = want
        got = CHIPS[chip]
        asserts.equals(env, arch, got.arch, chip + ".arch")
        asserts.equals(env, gcc, got.gcc, chip + ".gcc")
        asserts.equals(env, tool_prefix, got.tool_prefix, chip + ".tool_prefix")
        asserts.equals(env, cpu, got.cpu_constraint, chip + ".cpu_constraint")
        asserts.equals(env, qemu_machine, got.qemu_machine, chip + ".qemu_machine")
        asserts.equals(env, libs_package, got.libs_package, chip + ".libs_package")
        asserts.equals(env, bootloader_offset, got.bootloader_offset, chip + ".bootloader_offset")
    return unittest.end(env)

chips_table_test = unittest.make(_chips_table_impl)
