"""The esp_idf module extension: the ESP-IDF source and the archives the rules use."""

def _placeholder_repo_impl(rctx):
    rctx.file("BUILD.bazel", 'filegroup(name = "all", srcs = [], visibility = ["//visibility:public"])\n')

_placeholder_repo = repository_rule(implementation = _placeholder_repo_impl)

def _esp_idf_impl(module_ctx):
    # TODO(pr-3): implement — esp_idf_src from the pinned esp-idf-v6.1.1.zip (sha256
    # 07572e75dd4ea96aea493af1614f3314ea90c5e205259b485d2c809e8d45986d), with :all excluding .git,
    # docs, examples and **/test_apps.
    _placeholder_repo(name = "esp_idf_src")
    return module_ctx.extension_metadata(reproducible = True)

esp_idf = module_extension(
    implementation = _esp_idf_impl,
    doc = "Creates esp_idf_src, the ESP-IDF v6.1.1 source tree (@esp_idf_src//:all).",
)
