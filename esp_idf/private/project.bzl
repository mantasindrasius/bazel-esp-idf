"""esp_idf_project_tree: the CMake project directory of one firmware.

The rule declares the files of a minimal ESP-IDF CMake project — a top-level
`CMakeLists.txt`, the `main` component with the firmware's sources, the
firmware's components (local `esp_idf_component`s and managed registry
components), the custom partition table, and the project's `sdkconfig.defaults`
with the reproducible-build setting and the chip's `CONFIG_IDF_TARGET` appended
— under one common directory, so the source-path build points CMake at it.
"""

load(":component.bzl", "EspIdfComponentInfo")

# The anchor file every component repository ships inside its archive; it marks
# the archive root so the managed component's files can be laid out relative to
# it (the same pattern as @esp_idf_src//:IDF_ROOT).
_COMPONENT_ROOT = "IDF_COMPONENT_ROOT"

def _component_rel_path(file, package, component):
    """The path of `file` relative to `package` (the component's own layout)."""
    marker = package + "/"
    index = file.short_path.rfind(marker)
    if index < 0:
        fail("esp_idf_project_tree: the file '{}' of component '{}' is not in its package " +
             "'{}'; a component's sources and headers must be its package's own files".format(
                 file.short_path,
                 component,
                 package,
             ))
    return file.short_path[index + len(marker):]

def _ordered_components(direct):
    """The direct components and their transitive `deps`, deps first, without duplicates."""
    ordered = []
    seen = {}
    path = []

    def add(info):
        if info.name in path:
            fail("esp_idf_project_tree: the components form a cycle at '{}'".format(info.name))
        if info.name in seen:
            return
        seen[info.name] = True
        path.append(info.name)
        for dep in info.deps:
            add(dep)
        path.pop()
        ordered.append(info)

    for info in direct:
        add(info)
    return ordered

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

    # The firmware's components: local esp_idf_components (with their transitive deps) as
    # components/<name>/ directories, and the managed registry components as components/<name>/
    # trees laid out from their archive. The main component REQUIRES every one of them.
    components = []
    managed = []
    seen_dirs = {}
    for info in _ordered_components([c[EspIdfComponentInfo] for c in ctx.attr.components]):
        if info.name in seen_dirs:
            fail(("esp_idf_project_tree: duplicate component name '{}': a local component and " +
                  "a managed component (or two local ones) share it").format(info.name))
        seen_dirs[info.name] = True
        component_files = []
        for file in info.srcs + info.hdrs:
            rel = _component_rel_path(file, info.package, info.name)
            copied = ctx.actions.declare_file(prefix + "components/" + info.name + "/" + rel)
            ctx.actions.symlink(output = copied, target_file = file)
            component_files.append(copied)
        components.append((info, component_files))
        files.extend(component_files)
    for target in ctx.attr.managed_components:
        component_files = target[DefaultInfo].files.to_list()
        anchor = None
        for file in component_files:
            if file.basename == _COMPONENT_ROOT:
                anchor = file
                break
        if anchor == None:
            fail("esp_idf_project_tree: the managed component target '{}' does not come from " +
                 "the @idf_components hub (its archive has no {} anchor)".format(
                     target.label,
                     _COMPONENT_ROOT,
                 ))
        root = anchor.path[:anchor.path.rfind(_COMPONENT_ROOT) - 1]
        name = target.label.name
        if "__" in name:
            name = name.split("__", 1)[1]
        if name in seen_dirs:
            fail(("esp_idf_project_tree: duplicate component name '{}': a local component and " +
                  "a managed component (or two managed ones) share it").format(name))
        seen_dirs[name] = True
        tree_files = []
        for file in component_files:
            if file == anchor or file.short_path.startswith("bazel-out/"):
                continue
            if not file.path.startswith(root + "/"):
                fail("esp_idf_project_tree: the file '{}' of the managed component '{}' is " +
                     "outside its archive root '{}'".format(file.path, target.label.name, root))
            rel = file.path[len(root) + 1:]
            copied = ctx.actions.declare_file(prefix + "components/" + name + "/" + rel)
            ctx.actions.symlink(output = copied, target_file = file)
            tree_files.append(copied)
        managed.append((name, tree_files))
        files.extend(tree_files)

    requires = [info.name for info, _ in components] + [name for name, _ in managed]
    register = "idf_component_register(SRCS {} INCLUDE_DIRS \".\"{}".format(
        " ".join(["\"{}\"".format(src) for src in srcs]),
        " REQUIRES \"{}\"".format("\" \"".join(requires)) if requires else "",
    )
    main_cmakelists = ctx.actions.declare_file(prefix + "main/CMakeLists.txt")
    ctx.actions.write(main_cmakelists, register + ")\n")
    files.append(main_cmakelists)

    # Each local component's CMakeLists.txt: what idf_component_register gets, exactly what the
    # component's EspIdfComponentInfo carries. `deps` are the component names of the required
    # components.
    for info, _ in components:
        requires = list(info.requires) + [dep.name for dep in info.deps]
        register = "idf_component_register(SRCS {} INCLUDE_DIRS {}{}".format(
            " ".join(["\"{}\"".format(src.basename) for src in info.srcs]),
            " ".join(["\"{}\"".format(inc) for inc in info.includes]),
            " REQUIRES \"{}\"".format("\" \"".join(requires)) if requires else "",
        )
        if info.priv_requires:
            register += " PRIV_REQUIRES \"{}\"".format("\" \"".join(info.priv_requires))
        component_cmakelists = ctx.actions.declare_file(prefix + "components/" + info.name + "/CMakeLists.txt")
        ctx.actions.write(component_cmakelists, register + ")\n")
        files.append(component_cmakelists)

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

    # The project's sdkconfig defaults: the user's file, with the settings the rule owns appended.
    # Later settings win in ESP-IDF's kconfig, so the appended CONFIG_IDF_TARGET is what the build
    # gets — and the target check (sdkconfig_target_check.sh) makes sure the user's file never
    # disagreed with it silently. A custom partition table switches the partition table away from
    # IDF's built-in one and names the CSV the project tree carries.
    sdkconfig = ctx.actions.declare_file(prefix + "sdkconfig.defaults")
    appended = ("printf '\\nCONFIG_APP_REPRODUCIBLE_BUILD=y\\n' >> \"$2\" && " +
                "printf 'CONFIG_IDF_TARGET=\"%s\"\\n' \"$3\" >> \"$2\"")
    command = "cat \"$1\" > \"$2\" && " + appended
    arguments = [ctx.file.sdkconfig.path, sdkconfig.path, ctx.attr.chip]
    if ctx.file.partitions:
        command += " && " + ("printf 'CONFIG_PARTITION_TABLE_CUSTOM=y\\n' >> \"$2\" && " +
                             "printf 'CONFIG_PARTITION_TABLE_CUSTOM_FILENAME=\"%s\"\\n' \"$4\" >> \"$2\"")
        arguments.append(ctx.file.partitions.basename)

        # The CSV joins the project tree under the tree root, under the name the sdkconfig names.
        csv = ctx.actions.declare_file(prefix + ctx.file.partitions.basename)
        ctx.actions.symlink(output = csv, target_file = ctx.file.partitions)
        files.append(csv)
    ctx.actions.run_shell(
        inputs = [ctx.file.sdkconfig] + ([ctx.file.partitions] if ctx.file.partitions else []),
        outputs = [sdkconfig],
        command = command,
        arguments = arguments,
    )
    files.append(sdkconfig)

    return [DefaultInfo(files = depset(files))]

esp_idf_project_tree = rule(
    implementation = _esp_idf_project_tree_impl,
    attrs = {
        "chip": attr.string(mandatory = True),
        "components": attr.label_list(providers = [EspIdfComponentInfo]),
        "managed_components": attr.label_list(),
        "partitions": attr.label(allow_single_file = [".csv"]),
        "project_name": attr.string(mandatory = True),
        "sdkconfig": attr.label(allow_single_file = True, mandatory = True),
        "srcs": attr.label_list(allow_files = True, mandatory = True),
    },
    doc = "The ESP-IDF CMake project tree of one firmware (the rule's files under a common directory).",
)
