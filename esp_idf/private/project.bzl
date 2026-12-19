"""esp_idf_project_tree: the CMake project directory of one firmware.

The rule declares the files of a minimal ESP-IDF CMake project — a top-level
`CMakeLists.txt`, the `main` component with the firmware's sources, and the
project's `sdkconfig.defaults` with the reproducible-build setting and the
chip's `CONFIG_IDF_TARGET` appended — under one common directory, so the
source-path build points CMake at it.
"""

def _esp_idf_project_tree_impl(ctx):
    prefix = ctx.attr.name + "/"
    files = []

    cmakelists = ctx.actions.declare_file(prefix + "CMakeLists.txt")
    ctx.actions.write(
        cmakelists,
        "cmake_minimum_required(VERSION 3.16)\n" +
        "include($ENV{IDF_PATH}/tools/cmake/project.cmake)\n" +
        "project({})\n".format(ctx.attr.project_name),
    )
    files.append(cmakelists)

    srcs = [src.basename for src in ctx.files.srcs]
    if not srcs:
        fail("esp_idf_project_tree: 'srcs' must not be empty")
    main_cmakelists = ctx.actions.declare_file(prefix + "main/CMakeLists.txt")
    ctx.actions.write(
        main_cmakelists,
        "idf_component_register(SRCS {} INCLUDE_DIRS \".\")\n".format(
            " ".join(["\"{}\"".format(src) for src in srcs]),
        ),
    )
    files.append(main_cmakelists)

    seen = {}
    for src in ctx.files.srcs:
        if src.basename in seen:
            fail("esp_idf_project_tree: duplicate src basename '{}': '{}' and '{}'".format(
                src.basename,
                seen[src.basename],
                src.path,
            ))
        seen[src.basename] = src.path
        copied = ctx.actions.declare_file(prefix + "main/" + src.basename)
        ctx.actions.symlink(output = copied, target_file = src)
        files.append(copied)

    # The project's sdkconfig defaults: the user's file, with the settings the
    # rule owns appended. Later settings win in ESP-IDF's kconfig, so the
    # appended CONFIG_IDF_TARGET is what the build gets — and the target check
    # (sdkconfig_target_check.sh) makes sure the user's file never disagreed
    # with it silently.
    sdkconfig = ctx.actions.declare_file(prefix + "sdkconfig.defaults")
    ctx.actions.run_shell(
        inputs = [ctx.file.sdkconfig],
        outputs = [sdkconfig],
        command = "cat \"$1\" > \"$2\" && " +
                  "printf '\\nCONFIG_APP_REPRODUCIBLE_BUILD=y\\n' >> \"$2\" && " +
                  "printf 'CONFIG_IDF_TARGET=\"%s\"\\n' \"$3\" >> \"$2\"",
        arguments = [ctx.file.sdkconfig.path, sdkconfig.path, ctx.attr.chip],
    )
    files.append(sdkconfig)

    return [DefaultInfo(files = depset(files))]

esp_idf_project_tree = rule(
    implementation = _esp_idf_project_tree_impl,
    attrs = {
        "chip": attr.string(mandatory = True),
        "project_name": attr.string(mandatory = True),
        "sdkconfig": attr.label(allow_single_file = True, mandatory = True),
        "srcs": attr.label_list(allow_files = True, mandatory = True),
    },
    doc = "The ESP-IDF CMake project tree of one firmware (the rule's files under a common directory).",
)
