"""esp_idf_component: a local ESP-IDF component that both build paths can use.

One macro, two targets in the component's own package:

- `<name>_cc`, a header-only `cc_library` carrying the public headers and the
  include directories: the include paths the prebuilt path reaches through
  `CcInfo` (the chip toolchain compiles it wherever the firmware's
  platform-transitioned `cc_binary` uses it);
- `<name>`, the rule that carries `EspIdfComponentInfo` and the sources.

The sources are compiled by the firmware, not here: the component cannot know
the chip (the prebuilt path compiles them with the libs package's response
files, the source path registers them with CMake), so the rule only carries
what both paths read.
"""

load("@rules_cc//cc/common:cc_info.bzl", "CcInfo")
load("@rules_cc//cc:cc_library.bzl", "cc_library")

EspIdfComponentInfo = provider(
    doc = "A local ESP-IDF component: what `idf_component_register` gets on the source path, and the cc_library inputs on the prebuilt path.",
    fields = {
        "name": "str: the component name (the directory name under components/)",
        "srcs": "list[File]: the C/C++ sources",
        "hdrs": "list[File]: the public headers",
        "includes": "list[str]: public include directories, relative to the component's package",
        "requires": "list[str]: public IDF component dependencies (REQUIRES)",
        "priv_requires": "list[str]: private IDF component dependencies (PRIV_REQUIRES)",
        "deps": "list[EspIdfComponentInfo]: other esp_idf_component targets this one requires",
        "package": "str: the component's Bazel package; anchors the files' layout in the source path's project tree",
    },
)

def _esp_idf_component_info_impl(ctx):
    return [
        DefaultInfo(files = depset(ctx.files.srcs)),
        ctx.attr.cc[CcInfo],
        EspIdfComponentInfo(
            name = ctx.attr.component_name,
            srcs = ctx.files.srcs,
            hdrs = ctx.files.hdrs,
            includes = ctx.attr.includes,
            requires = ctx.attr.requires,
            priv_requires = ctx.attr.priv_requires,
            deps = [dep[EspIdfComponentInfo] for dep in ctx.attr.deps],
            package = ctx.label.package,
        ),
    ]

_esp_idf_component_info = rule(
    implementation = _esp_idf_component_info_impl,
    attrs = {
        "cc": attr.label(mandatory = True, providers = [CcInfo], doc = "The component's header-only cc_library."),
        "component_name": attr.string(mandatory = True),
        "deps": attr.label_list(providers = [EspIdfComponentInfo]),
        "hdrs": attr.label_list(allow_files = [".h", ".hpp"]),
        "includes": attr.string_list(),
        "priv_requires": attr.string_list(),
        "requires": attr.string_list(),
        "srcs": attr.label_list(allow_files = [".c", ".cc", ".cpp", ".S"]),
    },
    doc = "The provider target of one esp_idf_component; created by the esp_idf_component macro.",
)

def esp_idf_component(name, srcs = [], hdrs = [], includes = [], requires = [], priv_requires = [], deps = [], visibility = None, tags = None):
    """A local ESP-IDF component, for `esp_idf_firmware(components = [...])` on either path.

    Args:
      name: the component name (the directory name under components/ on the source path).
      srcs: the C/C++ sources.
      hdrs: the public headers.
      includes: public include directories, relative to this package (`includes = ["include"]`
        for headers under `include/`).
      requires: public IDF component dependencies (REQUIRES), by component name.
      priv_requires: private IDF component dependencies (PRIV_REQUIRES).
      deps: other esp_idf_component targets this component requires.
      visibility: the visibility of the component target.
      tags: tags of the component target.
    """
    cc_name = name + "_cc"
    cc_deps = []
    for dep in deps:
        dep_label = native.package_relative_label(dep)
        cc_deps.append(dep_label.relative(dep_label.name + "_cc"))

    # Public: the firmware's package links it from another package whenever the component is
    # used. The name carries the owner (`<name>_cc`); the header-only library compiles nothing.
    cc_library(
        name = cc_name,
        hdrs = hdrs,
        includes = includes,
        deps = cc_deps,
        tags = ["manual"],
        visibility = ["//visibility:public"],
    )
    _esp_idf_component_info(
        name = name,
        cc = ":" + cc_name,
        component_name = name,
        srcs = srcs,
        hdrs = hdrs,
        includes = includes,
        requires = requires,
        priv_requires = priv_requires,
        deps = deps,
        tags = tags,
        visibility = visibility,
    )
