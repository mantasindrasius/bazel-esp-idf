"""esp_idf_component: a local ESP-IDF component that both build paths can use."""

EspIdfComponentInfo = provider(
    doc = "A local ESP-IDF component: what `idf_component_register` gets on the source path, and the cc_library inputs on the prebuilt path.",
    fields = {
        "name": "str: the component name (the directory name under components/)",
        "srcs": "list[File]: the C/C++ sources",
        "hdrs": "list[File]: the public headers",
        "includes": "list[str]: public include directories, relative to the component's package",
        "requires": "list[str]: public IDF component dependencies (REQUIRES)",
        "priv_requires": "list[str]: private IDF component dependencies (PRIV_REQUIRES)",
        "deps": "list[Target]: other esp_idf_component targets",
    },
)

def _esp_idf_component_impl(ctx):
    # TODO(pr-8): implement — forward the attributes; placeholders until then.
    return [
        DefaultInfo(files = depset()),
        EspIdfComponentInfo(name = ctx.label.name, srcs = [], hdrs = [], includes = [], requires = [], priv_requires = [], deps = []),
    ]

esp_idf_component = rule(
    implementation = _esp_idf_component_impl,
    attrs = {
        "deps": attr.label_list(providers = [EspIdfComponentInfo]),
        "hdrs": attr.label_list(allow_files = [".h", ".hpp"]),
        "includes": attr.string_list(),
        "priv_requires": attr.string_list(),
        "requires": attr.string_list(),
        "srcs": attr.label_list(allow_files = [".c", ".cc", ".cpp", ".S"]),
    },
    doc = "A local ESP-IDF component, for `esp_idf_firmware(components = [...])` on either path.",
)
