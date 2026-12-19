"""esp_idf_project_tree: the CMake project directory of one firmware."""

def _esp_idf_project_tree_impl(ctx):
    # TODO(pr-3): implement — top-level CMakeLists.txt, main/ with the srcs and a generated
    # idf_component_register, and sdkconfig.defaults with CONFIG_APP_REPRODUCIBLE_BUILD=y and
    # CONFIG_IDF_TARGET forced.
    tree = ctx.actions.declare_directory(ctx.label.name)
    ctx.actions.run_shell(outputs = [tree], command = 'mkdir -p "$1"', arguments = [tree.path])
    return [DefaultInfo(files = depset([tree]))]

esp_idf_project_tree = rule(
    implementation = _esp_idf_project_tree_impl,
    attrs = {
        "chip": attr.string(mandatory = True),
        "project_name": attr.string(mandatory = True),
        "sdkconfig": attr.label(allow_single_file = True),
        "srcs": attr.label_list(allow_files = True),
    },
    doc = "The ESP-IDF CMake project tree (a directory) of one firmware.",
)
