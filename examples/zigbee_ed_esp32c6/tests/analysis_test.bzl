"""QEMU has no machine for this chip: esp_idf_qemu_test fails at analysis and names the chip."""

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def _qemu_unsupported_test_impl(ctx):
    env = analysistest.begin(ctx)
    asserts.expect_failure(env, ctx.attr.chip)
    return analysistest.end(env)

qemu_unsupported_test = analysistest.make(
    _qemu_unsupported_test_impl,
    expect_failure = True,
    attrs = {"chip": attr.string(mandatory = True)},
)
