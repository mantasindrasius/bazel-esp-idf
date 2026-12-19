"""esp_idf_libs_repo: an arduino-esp32 `<chip>-libs` package with a BUILD file generated from its flags."""

load(":libs_build.bzl", "libs_build_content")

def _esp_idf_libs_repo_impl(rctx):
    # TODO(pr-6): implement — download_and_extract(url, sha256, strip_prefix = "<chip>-libs"), read
    # flags/*, write libs_build_content(chip, flags) as BUILD.bazel.
    rctx.file("BUILD.bazel", libs_build_content(rctx.attr.chip, {}))

esp_idf_libs_repo = repository_rule(
    implementation = _esp_idf_libs_repo_impl,
    attrs = {
        "chip": attr.string(mandatory = True),
        "sha256": attr.string(mandatory = True),
        "url": attr.string(mandatory = True),
    },
    doc = "The arduino-esp32 `<chip>-libs` package (prebuilt ESP-IDF archives, headers, linker scripts).",
)
