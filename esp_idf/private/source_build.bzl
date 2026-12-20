"""The source path: ESP-IDF's own CMake build, run by rules_foreign_cc, and its outputs as EspIdfFirmwareInfo.

The build is one opaque `rules_foreign_cc` `cmake()` action in the host
configuration (rules_foreign_cc 0.17.0 fails for an xtensa or riscv32 target
platform). Everything it needs reaches it through this module's own targets:

- the chip compiler comes from `esp_idf_toolchain_bundle`; the action's `PATH`
  reaches it through the shim below, and IDF's own `toolchain-<chip>.cmake`
  selects `xtensa-esp32-elf-gcc` (or `riscv32-esp-elf-gcc`) by name;
- the host zig toolchain's flags, which rules_foreign_cc fills into the CMake
  cache, are cleared (`CMAKE_AR`, `CMAKE_RANLIB`, the `CMAKE_*_FLAGS` and
  `CMAKE_*_LINKER_FLAGS` cache entries), because they break the chip compiler;
- `PATH` comes first through a shim directory (`source_path_shim_<chip>` in
  `esp_idf/private`): a `git` that exits 1 (IDF must never see host git), the
  pinned `ninja` (IDF's bootloader is an ExternalProject and finds ninja only
  through `PATH`), `python` / `idf_python` (the hermetic launcher), and a
  wrapper per tool of the chip archive under its prefixed name — the gcc
  drivers with `GCC_EXEC_PREFIX`, and ar, ranlib, nm, objcopy, objdump, ld, ...
  — so CMake's binutils lookup never reaches the host's `/usr/bin`;
- `IDF_PATH` points at `@esp_idf_src` through `esp_idf_src_root`, a Label —
  never a hardcoded `external/<repo>` path;
- `PYTHON` is the hermetic `idf_python` launcher with `PYTHON_DEPS_CHECKED=1`,
  which turns off IDF's dependency check (it expects a venv);
- the outputs are copied out of the build tree by a `postfix_script` that uses
  `$$BUILD_TMPDIR$$` (no trailing `$$`).
"""

load("@rules_foreign_cc//foreign_cc:defs.bzl", "cmake")
load("//esp_idf:chips.bzl", "CHIPS")
load(":component.bzl", "EspIdfComponentInfo")
load(":providers.bzl", "EspIdfFirmwareInfo", "EspIdfToolchainBundleInfo")

# The apparent module name of bazel_esp_idf. It resolves both in this module's
# own workspace (a module may name itself) and in every consumer (the
# bazel_dep name), so the labels below are correct in both.
_SELF = "@bazel_esp_idf"

_IDF_PYTHON = Label(_SELF + "//esp_idf/private:idf_python")
_FLASH_ARGS_PY = Label(_SELF + "//esp_idf/private:flash_args.py")
_CHECK_SCRIPT = Label(_SELF + "//esp_idf/private:sdkconfig_target_check.sh")
_IDF_ALL = Label("@esp_idf_src//:all")
_IDF_ANCHOR = Label("@esp_idf_src//:IDF_ROOT")

# The compiler drivers of the gcc family need GCC_EXEC_PREFIX: the dynconfig
# compilers resolve their own install prefix absolutely (the build machine's
# path), which is wrong in the build sandbox. The wrapper scripts set it to the
# compiler archive's lib/gcc directory before exec'ing the real driver; every
# other tool of the archive (as, ld, ar, objcopy, ...) needs no prefix and gets
# a plain exec wrapper in the shim under its own name.
_DRIVERS = ("gcc", "g++", "c++")

def _relpath(from_dir, to):
    """The path of `to` relative to the directory `from_dir` (both exec-root-relative)."""
    f = from_dir.split("/")
    t = to.split("/")
    common = 0
    for i in range(min(len(f), len(t))):
        if f[i] != t[i]:
            break
        common = i + 1
    parts = [".."] * (len(f) - common) + t[common:]
    return "/".join(parts) if parts else "."

def _path_shim_impl(ctx):
    """A directory for the build action's PATH: no host git, pinned ninja, the chip compiler."""
    bundle = ctx.attr.bundle[EspIdfToolchainBundleInfo]
    tree = ctx.actions.declare_directory(ctx.attr.name)

    launcher = ctx.attr.idf_python[DefaultInfo].files_to_run.executable
    launcher_script = ctx.actions.declare_file(ctx.attr.name + "_idf_python.sh")
    ctx.actions.write(
        launcher_script,
        "#!/bin/sh\n" +
        "# The hermetic IDF Python launcher; EXT_BUILD_ROOT is exported by the build script.\n" +
        "exec \"$EXT_BUILD_ROOT/{}\" \"$@\"\n".format(launcher.path),
    )

    git_script = ctx.actions.declare_file(ctx.attr.name + "_git.sh")
    ctx.actions.write(
        git_script,
        "#!/bin/sh\n" +
        "echo 'bazel_esp_idf: the ESP-IDF source-path build must not use host git' >&2\n" +
        "exit 1\n",
    )

    tool = ctx.toolchains["@rules_foreign_cc//toolchains:ninja_toolchain"].data
    if tool.path == None:
        fail("esp_idf path shim: the ninja toolchain has no binary")
    ninja_targets = tool.tools if tool.tools != None else ([tool.target] if tool.target else [])
    ninja_files = depset(transitive = [t[DefaultInfo].files for t in ninja_targets])

    archive_root = "/".join(bundle.bin_dir.split("/")[:-1])
    lines = [
        "cp \"$2\" \"$1/git\" && chmod +x \"$1/git\"",
        "cp \"$3\" \"$1/idf_python\" && chmod +x \"$1/idf_python\"",
        # IDF's gdbinit.cmake runs a bare `python` off PATH (not ${PYTHON});
        # without this entry that is the host's /usr/bin/python where one exists.
        "cp \"$3\" \"$1/python\" && chmod +x \"$1/python\"",
        "ln -s \"{}\" \"$1/ninja\"".format(_relpath(tree.path, tool.path)),
        "ln -s \"{}\" \"$1/ccbin\"".format(_relpath(tree.path, bundle.bin_dir)),
    ]
    for f in ctx.attr.bundle[DefaultInfo].files.to_list():
        if f.dirname != bundle.bin_dir:
            continue
        suffix = f.basename[len(bundle.tool_prefix):] if f.basename.startswith(bundle.tool_prefix) else None
        if suffix == None:
            continue
        if not (suffix in _DRIVERS or suffix.startswith("gcc-")):
            # The archive's other tools (ar, ranlib, nm, objcopy, objdump, ld,
            # ...) under their own prefixed names, beside the compiler: CMake
            # looks for `<prefix>ar` and friends in the compiler's directory —
            # this one — and otherwise takes the host's /usr/bin/ar, ranlib, nm,
            # ld and objdump (on macOS Apple's, which read no ELF; ldgen's
            # `objdump -h` of the chip libraries is CMAKE_OBJDUMP). A wrapper
            # that execs the real path, not a symlink: on macOS the xtensa
            # toolchain's per-chip tools are one dispatcher that picks the chip
            # config from its argv[0] name and runs the generic tool found next
            # to that path.
            tool_wrapper = "#!/bin/sh\nexec \"$EXT_BUILD_ROOT/{}/{}\" \"$@\"\n".format(bundle.bin_dir, f.basename)
            lines.append("printf %s > \"$1/{}\" && chmod +x \"$1/{}\"".format(f.basename, f.basename) % _shell_quote(tool_wrapper))
            continue
        wrapper = (
            "#!/bin/sh\n" +
            "export GCC_EXEC_PREFIX=\"$EXT_BUILD_ROOT/{}/lib/gcc/\"\n".format(archive_root) +
            "exec \"$EXT_BUILD_ROOT/{}/{}\" \"$@\"\n".format(bundle.bin_dir, f.basename)
        )
        lines.append("printf %s > \"$1/{}\" && chmod +x \"$1/{}\"".format(f.basename, f.basename) % _shell_quote(wrapper))
    ctx.actions.run_shell(
        inputs = [git_script, launcher_script] + ninja_files.to_list(),
        outputs = [tree],
        arguments = [tree.path, git_script.path, launcher_script.path],
        command = " && ".join(lines),
    )

    return [DefaultInfo(files = depset([tree]))]

def _shell_quote(text):
    """Single-quote `text` for a printf '%s' shell command."""
    return "'" + text.replace("'", "'\\''") + "'"

path_shim = rule(
    implementation = _path_shim_impl,
    toolchains = ["@rules_foreign_cc//toolchains:ninja_toolchain"],
    attrs = {
        "bundle": attr.label(mandatory = True, providers = [EspIdfToolchainBundleInfo]),
        "idf_python": attr.label(default = _IDF_PYTHON),
    },
    doc = "The PATH shim of one chip: no host git, pinned ninja, the chip compiler's bin directory.",
)

def _idf_root_impl(ctx):
    tree = ctx.actions.declare_directory(ctx.attr.name)
    ctx.actions.run_shell(
        inputs = [ctx.file.anchor],
        outputs = [tree],
        command = "ln -s \"$2\" \"$1/idf\"",
        arguments = [tree.path, _relpath(tree.path, ctx.file.anchor.dirname)],
    )
    return [DefaultInfo(files = depset([tree]))]

idf_root = rule(
    implementation = _idf_root_impl,
    attrs = {
        "anchor": attr.label(default = _IDF_ANCHOR, allow_single_file = True),
    },
    doc = "A directory whose `idf` entry links to the root of @esp_idf_src (IDF_PATH).",
)

def _sdkconfig_target_check_impl(ctx):
    """Review Focus 1: an sdkconfig for another chip fails the build before CMake runs."""
    stamp = ctx.actions.declare_file(ctx.attr.name + ".stamp")
    ctx.actions.run_shell(
        inputs = [ctx.file._check_script, ctx.file.sdkconfig],
        outputs = [stamp],
        command = "sh \"$1\" \"$2\" \"$3\" && : > \"$4\"",
        arguments = [ctx.file._check_script.path, ctx.file.sdkconfig.path, ctx.attr.chip, stamp.path],
        progress_message = "Checking the sdkconfig target of {}".format(ctx.label),
    )
    return [DefaultInfo(files = depset([stamp]))]

sdkconfig_target_check = rule(
    implementation = _sdkconfig_target_check_impl,
    attrs = {
        "chip": attr.string(mandatory = True),
        "sdkconfig": attr.label(allow_single_file = True, mandatory = True),
        "_check_script": attr.label(default = _CHECK_SCRIPT, allow_single_file = True),
    },
    doc = "Fails the build when the project sdkconfig names a target other than `chip`.",
)

def esp_idf_source_build(name, project, chip, toolchain_bundle, sdkconfig_check, project_name, **kwargs):
    """The ESP-IDF build of `project` for `chip`.

    Produces `<name>.elf`, `<name>.bin`, `<name>.bootloader.bin`,
    `<name>.partition-table.bin` and `<name>.flasher_args.json` as the rule's
    files (the paths inside the rule's output directory, not the file names).
    """
    shim = _SELF + "//esp_idf/private:source_path_shim_" + chip
    if chip not in CHIPS:
        fail("esp_idf_source_build: unknown chip '{}'; the chips of bazel_esp_idf are: {}".format(
            chip,
            ", ".join(sorted(CHIPS.keys())),
        ))

    install = "$$INSTALLDIR"
    tmp = "$$BUILD_TMPDIR"
    cmake(
        name = name,
        lib_source = project,
        build_data = [
            sdkconfig_check,
            toolchain_bundle,
            Label(shim),
            Label(_SELF + "//esp_idf/private:esp_idf_src_root"),
            _IDF_ALL,
            _IDF_PYTHON,
        ],
        cache_entries = {
            "IDF_TARGET": chip,
            "PYTHON": "$(execpath {})/idf_python".format(shim),
            "PYTHON_DEPS_CHECKED": "1",
            # IDF would otherwise write the generated sdkconfig into the
            # project tree (an action output of another rule); keep it in the
            # build tree instead.
            "SDKCONFIG": tmp + "/sdkconfig",  # The host (zig) toolchain values that rules_foreign_cc fills in
            # break the chip compiler; an empty value wipes the entry entirely.
            "CMAKE_AR": "",
            "CMAKE_RANLIB": "",
            # rules_foreign_cc derives the build type from the exec configuration's
            # compilation mode — opt on every exec action — and CMake's Release adds
            # `-O3 -DNDEBUG` beside the sdkconfig's own `-Og`: with NDEBUG the
            # assertions of ESP_ERROR_CHECK and FreeRTOS's stack checks compile out
            # and `--gc-sections` drops esp_err.o and stack_check.o, so the firmware
            # differs from the same project built by idf.py (which uses no build
            # type). An empty value wipes the entry: the sdkconfig decides.
            "CMAKE_BUILD_TYPE": "",
            "CMAKE_C_FLAGS": "",
            "CMAKE_CXX_FLAGS": "",
            "CMAKE_ASM_FLAGS": "",
            "CMAKE_EXE_LINKER_FLAGS": "",
            "CMAKE_SHARED_LINKER_FLAGS": "",
            "CMAKE_MODULE_LINKER_FLAGS": "",
        },
        env = {
            "IDF_PATH": "$(execpath {})/idf".format(_SELF + "//esp_idf/private:esp_idf_src_root"),
            "IDF_COMPONENT_MANAGER": "0",
            "IDF_SKIP_CHECK_SUBMODULES": "1",
            "IDF_VER": "v6.1.1",
            "PATH": "$(execpath {}):/usr/bin:/bin".format(shim),
        },
        generate_crosstool_file = False,
        generate_args = ["-GNinja"],
        install = False,
        out_data_files = [
            project_name + ".elf",
            project_name + ".bin",
            "bootloader/bootloader.bin",
            "partition_table/partition-table.bin",
            "flasher_args.json",
        ],
        postfix_script = " && ".join([
            'mkdir -p "{0}/bootloader" "{0}/partition_table"'.format(install),
            'cp "{}/{}.elf" "{}/"'.format(tmp, project_name, install),
            'cp "{}/{}.bin" "{}/"'.format(tmp, project_name, install),
            'cp "{}/bootloader/bootloader.bin" "{}/bootloader/"'.format(tmp, install),
            'cp "{}/partition_table/partition-table.bin" "{}/partition_table/"'.format(tmp, install),
            'cp "{}/flasher_args.json" "{}/"'.format(tmp, install),
        ]),
        **kwargs,
    )

_OUTPUT_SUFFIXES = {
    "elf": "/{project}.elf",
    "app_bin": "/{project}.bin",
    "bootloader_bin": "/bootloader/bootloader.bin",
    "partition_table_bin": "/partition_table/partition-table.bin",
    "flasher_args": "/flasher_args.json",
}

def _esp_idf_firmware_info_impl(ctx):
    chip = ctx.attr.chip
    if chip not in CHIPS:
        fail("esp_idf_firmware_info: unknown chip '{}'; the chips of bazel_esp_idf are: {}".format(
            chip,
            ", ".join(sorted(CHIPS.keys())),
        ))

    project = ctx.attr.project_name
    found = {}
    for f in ctx.attr.build[DefaultInfo].files.to_list():
        for group, pattern in _OUTPUT_SUFFIXES.items():
            if group not in found and f.path.endswith(pattern.format(project = project)):
                found[group] = f
    missing = sorted([group for group in _OUTPUT_SUFFIXES if group not in found])
    if missing:
        fail("esp_idf_firmware_info: the source build of '{}' produced no {}".format(
            project,
            ", ".join(missing),
        ))

    outputs = {}
    for group in ("elf", "app_bin", "bootloader_bin", "partition_table_bin", "flasher_args"):
        out = ctx.actions.declare_file("{}.{}".format(ctx.label.name, {
            "elf": "elf",
            "app_bin": "bin",
            "bootloader_bin": "bootloader.bin",
            "partition_table_bin": "partition-table.bin",
            "flasher_args": "flasher_args.json",
        }[group]))
        ctx.actions.symlink(output = out, target_file = found[group])
        outputs[group] = out

    # flasher_args.json -> flash_args.json: decimal offsets, image base names,
    # ascending offsets. The provider's flash_args maps the same offsets to the
    # firmware's images: the bootloader at the chip's bootloader offset, the
    # partition table at 0x8000 and the app at 0x10000 — the offsets of IDF's
    # default single-app factory table, which the conversion action's
    # flash_args.json records for real.
    flash_args_json = ctx.actions.declare_file("{}.flash_args.json".format(ctx.label.name))
    ctx.actions.run(
        arguments = [ctx.file._flash_args_py.path, outputs["flasher_args"].path, flash_args_json.path],
        executable = ctx.attr._idf_python[DefaultInfo].files_to_run,
        inputs = [ctx.file._flash_args_py, outputs["flasher_args"]],
        mnemonic = "IdfFlashArgs",
        outputs = [flash_args_json],
        progress_message = "Converting flasher_args.json of {}".format(ctx.label),
    )

    app_bin = outputs["app_bin"]
    bootloader_bin = outputs["bootloader_bin"]
    partition_table_bin = outputs["partition_table_bin"]
    return [
        DefaultInfo(files = depset([app_bin, bootloader_bin, partition_table_bin])),
        OutputGroupInfo(
            bootloader_bin = depset([bootloader_bin]),
            app_bin = depset([app_bin]),
            elf = depset([outputs["elf"]]),
            flash_args_json = depset([flash_args_json]),
            partition_table_bin = depset([partition_table_bin]),
        ),
        EspIdfFirmwareInfo(
            app_bin = app_bin,
            bootloader_bin = bootloader_bin,
            chip = chip,
            elf = outputs["elf"],
            flash_args = {
                CHIPS[chip].bootloader_offset: bootloader_bin,
                0x8000: partition_table_bin,
                0x10000: app_bin,
            },
            partition_table_bin = partition_table_bin,
        ),
    ]

esp_idf_firmware_info = rule(
    implementation = _esp_idf_firmware_info_impl,
    attrs = {
        "build": attr.label(mandatory = True),
        "chip": attr.string(mandatory = True),
        "components": attr.label_list(providers = [EspIdfComponentInfo]),
        "managed_components": attr.label_list(),
        "partitions": attr.label(allow_single_file = [".csv"]),
        "project_name": attr.string(mandatory = True),
        "_flash_args_py": attr.label(default = _FLASH_ARGS_PY, allow_single_file = True),
        "_idf_python": attr.label(default = _IDF_PYTHON),
    },
    doc = "A firmware's outputs as EspIdfFirmwareInfo; output groups elf, app_bin, bootloader_bin, partition_table_bin, flash_args_json.",
)
