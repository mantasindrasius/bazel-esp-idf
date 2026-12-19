"""Analysis tests of esp_idf_qemu_test."""

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def _unsupported_chip_test_impl(ctx):
    env = analysistest.begin(ctx)
    asserts.expect_failure(env, "esp32c6")
    asserts.expect_failure(env, "QEMU")
    return analysistest.end(env)

unsupported_chip_test = analysistest.make(_unsupported_chip_test_impl, expect_failure = True)
