"""Analysis tests of esp_idf_firmware."""

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def _managed_components_need_sdkconfig_test_impl(ctx):
    env = analysistest.begin(ctx)
    asserts.expect_failure(env, "managed_components work on the source path only")
    asserts.expect_failure(env, "add an sdkconfig")
    return analysistest.end(env)

managed_components_need_sdkconfig_test = analysistest.make(_managed_components_need_sdkconfig_test_impl, expect_failure = True)
