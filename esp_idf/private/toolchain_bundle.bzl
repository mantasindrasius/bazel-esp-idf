"""esp_idf_toolchain_bundle: the chip's C/C++ toolchain, handed to an action in the host configuration."""

load(":providers.bzl", "EspIdfToolchainBundleInfo")

def _esp_idf_toolchain_bundle_impl(ctx):
    # TODO(pr-3): implement — transition to //esp_idf/platforms:<chip>, resolve
    # @bazel_tools//tools/cpp:toolchain_type, return its files and the compiler's bin directory.
    return [
        DefaultInfo(files = depset()),
        EspIdfToolchainBundleInfo(bin_dir = "", tool_prefix = ""),
    ]

esp_idf_toolchain_bundle = rule(
    implementation = _esp_idf_toolchain_bundle_impl,
    attrs = {
        "chip": attr.string(mandatory = True, doc = "A key of CHIPS."),
    },
    doc = "The bazel_cc_hermetic toolchain of `chip`: its files and its bin directory.",
)
