"""esp_idf_toolchain_bundle: the chip's C/C++ toolchain, handed to an action in the host configuration.

The source-path CMake build runs in the host configuration (rules_foreign_cc
0.17.0 cannot drive an xtensa or riscv32 target platform), so it cannot resolve
the chip toolchain itself. This rule does: it transitions to the chip's
platform, resolves the `bazel_cc_hermetic` C++ toolchain there, and hands the
result to the build — the toolchain's files, and the compiler's bin directory
(exec-root-relative, read from the toolchain, never a hardcoded `external/`
path) for the build action's `PATH`.
"""

load("//esp_idf:chips.bzl", "CHIPS")
load(":providers.bzl", "EspIdfToolchainBundleInfo")

def _chip_transition_impl(settings, attr):
    _ignore = settings
    return {"//command_line_option:platforms": [Label("//esp_idf/platforms:" + attr.chip)]}

_chip_transition = transition(
    implementation = _chip_transition_impl,
    inputs = [],
    outputs = ["//command_line_option:platforms"],
)

def _cc_toolchain_of(ctx):
    """The resolved CcToolchainInfo of the rule's configuration."""
    info = ctx.toolchains["@bazel_tools//tools/cpp:toolchain_type"]
    if info == None:
        fail("esp_idf_toolchain_bundle: no C++ toolchain resolved")
    if hasattr(info, "cc_provider_in_toolchain") and hasattr(info, "cc"):
        return info.cc
    return info

def _esp_idf_toolchain_bundle_impl(ctx):
    chip = ctx.attr.chip
    if chip not in CHIPS:
        fail("esp_idf_toolchain_bundle: unknown chip '{}'; the chips of bazel_esp_idf are: {}".format(
            chip,
            ", ".join(sorted(CHIPS.keys())),
        ))
    toolchain = _cc_toolchain_of(ctx)
    prefix = CHIPS[chip].tool_prefix

    compiler = None
    for f in toolchain.all_files.to_list():
        if f.basename == prefix + "gcc":
            compiler = f
            break
    if compiler == None:
        fail("esp_idf_toolchain_bundle: the toolchain of chip '{}' has no '{}gcc'".format(chip, prefix))

    return [
        DefaultInfo(files = toolchain.all_files),
        EspIdfToolchainBundleInfo(
            bin_dir = compiler.dirname,
            tool_prefix = prefix,
        ),
    ]

esp_idf_toolchain_bundle = rule(
    implementation = _esp_idf_toolchain_bundle_impl,
    cfg = _chip_transition,
    fragments = ["cpp"],
    toolchains = ["@bazel_tools//tools/cpp:toolchain_type"],
    attrs = {
        "chip": attr.string(mandatory = True, doc = "A key of CHIPS."),
    },
    doc = "The bazel_cc_hermetic toolchain of `chip`: its files and its bin directory.",
)
