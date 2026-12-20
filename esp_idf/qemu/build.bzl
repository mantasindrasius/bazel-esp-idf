"""The hermetic QEMU build: the dependency prefix and the qemu-system binaries.

Two actions, both run by custom rules so that every tool they touch is
hermetic — the zig host compiler (the bazel_cc_hermetic toolchain of the exec
configuration), rules_foreign_cc's pinned ninja, and the hermetic Python of
the ESP-IDF build. QEMU, its dependencies (zlib, pkgconf, libffi, pixman,
dtc's libfdt, glib) and the meson that drives their builds are all pinned
source archives (esp_idf/qemu/sources.bzl); the meson is the wheel QEMU
vendors in its own source. Nothing host-provided is linked: the dependencies
are built `--default-library=static`, and the produced binaries load only the
host libc / libSystem of the zig target.

- `qemu_deps` builds the dependencies into one install prefix (a directory
  output) and writes the absolute install path it used into a marker file.
  Meson's generated .pc files embed that path, which is only valid inside the
  action's sandbox.
- `qemu` copies the prefix into its own tree, rewrites the recorded path in
  every .pc file to the copy (the marker file carries the old path), overlays
  QEMU's keycodemapdb subproject, and runs QEMU's configure (meson inside a
  venv it creates from the vendored wheel) and ninja for
  `--target-list=xtensa-softmmu,riscv32-softmmu`. The two binaries are the
  rule's outputs, exposed per architecture through output groups (see
  esp_idf/qemu/BUILD.bazel).

The build scripts are esp_idf/qemu/build_deps.sh and esp_idf/qemu/build_qemu.sh.
"""

_QEMU_DEPS_SCRIPT = Label("//esp_idf/qemu:build_deps.sh")
_QEMU_SCRIPT = Label("//esp_idf/qemu:build_qemu.sh")
_CC_TOOLCHAIN = "@bazel_tools//tools/cpp:toolchain_type"
_NINJA_TOOLCHAIN = "@rules_foreign_cc//toolchains:ninja_toolchain"
_MAKE_TOOLCHAIN = "@rules_foreign_cc//toolchains:make_toolchain"
_PY_TOOLCHAIN = "@rules_python//python:toolchain_type"

QemuDepsInfo = provider(
    doc = "The install prefix of the QEMU build's hermetic dependencies.",
    fields = {
        "install": "File: the prefix tree (bin, lib, include).",
        "marker": "File: the absolute install path the .pc files record.",
    },
)

def _zig_target(info):
    """The zig -target triple of the exec configuration's C++ toolchain."""
    cpu = info.cpu
    if cpu == "darwin_arm64":
        return "aarch64-macos"
    if cpu == "darwin_x86_64":
        return "x86_64-macos"

    # The hub's cc_toolchain sets target_system_name to the cc.target triple — the exact zig
    # -target with the glibc version (x86_64-linux-gnu.2.28). target_gnu_system_name carries
    # Bazel's default ("x86_64-unknown-linux-gnu") whenever the toolchain does not set it, and
    # appending the glibc version to that form yields a triple zig rejects ("unknown" vendor).
    declared = getattr(info, "target_system_name", None)
    gnu = getattr(info, "target_gnu_system_name", None)
    if declared and declared != gnu:
        return declared
    if gnu == None or gnu == "":
        # Bazel's legacy cpu names of the hosts bazel_cc_hermetic supports.
        gnu = {"k8": "x86_64-linux-gnu", "aarch64": "aarch64-linux-gnu"}.get(cpu)
    if gnu and "-gnu." in gnu:
        # Already a full triple with the glibc version (x86_64-linux-gnu.2.28).
        return gnu
    if gnu and gnu.endswith("-gnu"):
        glibc = getattr(info, "_abi_glibc_version", None)
        return gnu + ("." + glibc if glibc else "")
    fail("esp_idf/qemu: no zig -target for the host C++ toolchain (cpu {})".format(cpu))

def _zig_tools(ctx):
    """The zig-cc / zig-ar drivers and target triple of the exec configuration."""
    toolchain = ctx.toolchains[_CC_TOOLCHAIN]
    info = toolchain
    if hasattr(info, "cc_provider_in_toolchain") and hasattr(info, "cc"):
        info = info.cc
    cc = None
    ar = None
    for f in info.all_files.to_list():
        # A consumer's hub scopes the tool names with the module name
        # (bazel_esp_idf__zig-cc); match the suffix.
        if f.basename.endswith("zig-cc") and cc == None:
            cc = f
        elif f.basename.endswith("zig-ar") and ar == None:
            ar = f
    if cc == None or ar == None:
        fail("esp_idf/qemu: the host C++ toolchain has no zig-cc/zig-ar drivers")
    return cc, ar, _zig_target(info), info.all_files

def _ninja(ctx):
    """The pinned ninja of rules_foreign_cc: its path and its files (inputs).

    The binary of the toolchain repo is used directly; the toolchain's own
    path is a runfiles launcher that only works inside rules_foreign_cc's
    actions.
    """
    tool = ctx.toolchains[_NINJA_TOOLCHAIN].data
    if tool.path == None:
        fail("esp_idf/qemu: the ninja toolchain has no binary")
    ninja_targets = tool.tools if tool.tools != None else ([tool.target] if tool.target else [])
    files = depset(transitive = [t[DefaultInfo].files for t in ninja_targets])
    for f in files.to_list():
        if f.basename == "ninja" and f.path.startswith("external/"):
            return f.path, files
    return tool.path, files

def _make(ctx):
    """The pinned make of rules_foreign_cc: its path and its files (inputs)."""
    tool = ctx.toolchains[_MAKE_TOOLCHAIN].data
    if tool.path == None:
        fail("esp_idf/qemu: the make toolchain has no binary")
    make_targets = tool.tools if tool.tools != None else ([tool.target] if tool.target else [])
    files = depset(transitive = [t[DefaultInfo].files for t in make_targets])
    for f in files.to_list():
        if f.basename == "make" and f.path.startswith("external/"):
            return f.path, files
    return tool.path, files

def _python(ctx):
    """The hermetic Python interpreter of the toolchain."""
    runtime = ctx.toolchains[_PY_TOOLCHAIN].py3_runtime
    if runtime == None or runtime.interpreter == None:
        fail("esp_idf/qemu: no Python runtime resolved")
    return runtime.interpreter

def _src_root(attr):
    """The root directory of a source repository (the tree its anchor sits in)."""
    for f in attr[DefaultInfo].files.to_list():
        if f.basename == "SOURCE_ROOT":
            return f.dirname
    fail("esp_idf/qemu: the source repository has no SOURCE_ROOT anchor")

def _src_files(attr):
    return attr[DefaultInfo].files

def _qemu_deps_impl(ctx):
    cc, ar, target, toolchain_files = _zig_tools(ctx)
    ninja_path, ninja_files = _ninja(ctx)
    make_path, make_files = _make(ctx)
    py = _python(ctx)
    install = ctx.actions.declare_directory(ctx.attr.name + "_install")
    marker = ctx.actions.declare_file(ctx.attr.name + "_install.prefix")

    srcs = [
        ninja_files,
        make_files,
        toolchain_files,
        _src_files(ctx.attr._qemu_src),
        _src_files(ctx.attr._glib_src),
        _src_files(ctx.attr._zlib_src),
        _src_files(ctx.attr._libffi_src),
        _src_files(ctx.attr._pcre2_src),
        _src_files(ctx.attr._pixman_src),
        _src_files(ctx.attr._pkgconf_src),
        _src_files(ctx.attr._dtc_src),
        _src_files(ctx.attr._gvdb_src),
        _src_files(ctx.attr._libintl_src),
        _src_files(ctx.attr._libgcrypt_src),
        _src_files(ctx.attr._libgpgerror_src),
    ]
    libiconv_root = ""
    if ctx.attr.libiconv_src:
        srcs.append(_src_files(ctx.attr.libiconv_src))
        libiconv_root = _src_root(ctx.attr.libiconv_src)
    ctx.actions.run_shell(
        inputs = depset(
            [ctx.file._deps_script, py],
            transitive = srcs,
        ),
        outputs = [install, marker],
        arguments = [
            ctx.file._deps_script.path,
            py.path,
            cc.path,
            ar.path,
            target,
            ninja_path,
            make_path,
            _src_root(ctx.attr._qemu_src),
            _src_root(ctx.attr._glib_src),
            _src_root(ctx.attr._zlib_src),
            _src_root(ctx.attr._libffi_src),
            _src_root(ctx.attr._pcre2_src),
            _src_root(ctx.attr._pixman_src),
            _src_root(ctx.attr._pkgconf_src),
            _src_root(ctx.attr._dtc_src),
            _src_root(ctx.attr._gvdb_src),
            _src_root(ctx.attr._libintl_src),
            _src_root(ctx.attr._libgcrypt_src),
            _src_root(ctx.attr._libgpgerror_src),
            libiconv_root,
            install.path,
            marker.path,
        ],
        command = "\"$1\" \"${@:2}\"",
        progress_message = "Building QEMU's hermetic dependencies {}".format(ctx.label),
        mnemonic = "QemuDeps",
        use_default_shell_env = False,
    )
    return [
        DefaultInfo(files = depset([install, marker])),
        QemuDepsInfo(install = install, marker = marker),
    ]

qemu_deps = rule(
    implementation = _qemu_deps_impl,
    fragments = ["cpp"],
    toolchains = [_CC_TOOLCHAIN, _NINJA_TOOLCHAIN, _MAKE_TOOLCHAIN, _PY_TOOLCHAIN],
    attrs = {
        "_dtc_src": attr.label(default = Label("@qemu_dtc_src//:all")),
        "_deps_script": attr.label(default = _QEMU_DEPS_SCRIPT, allow_single_file = True),
        "_glib_src": attr.label(default = Label("@qemu_glib_src//:all")),
        "_gvdb_src": attr.label(default = Label("@qemu_gvdb_src//:all")),
        "_libffi_src": attr.label(default = Label("@qemu_libffi_src//:all")),
        "_libgcrypt_src": attr.label(default = Label("@qemu_libgcrypt_src//:all")),
        "_libgpgerror_src": attr.label(default = Label("@qemu_libgpgerror_src//:all")),
        "_libintl_src": attr.label(default = Label("@qemu_libintl_src//:all")),
        "_pcre2_src": attr.label(default = Label("@qemu_pcre2_src//:all")),
        "_pixman_src": attr.label(default = Label("@qemu_pixman_src//:all")),
        "_pkgconf_src": attr.label(default = Label("@qemu_pkgconf_src//:all")),
        "_qemu_src": attr.label(default = Label("@qemu_src//:all")),
        "_zlib_src": attr.label(default = Label("@qemu_zlib_src//:all")),
        "libiconv_src": attr.label(
            doc = "GNU libiconv's source (`@qemu_libiconv_src//:all`), built for a macOS host only; None elsewhere.",
        ),
    },
    doc = "Builds QEMU's hermetic dependencies (zlib, pkgconf, libffi, pixman, dtc, glib; GNU libiconv on macOS) into one install prefix.",
)

def _qemu_impl(ctx):
    cc, ar, target, toolchain_files = _zig_tools(ctx)
    ninja_path, ninja_files = _ninja(ctx)
    py = _python(ctx)
    deps = ctx.attr.deps[QemuDepsInfo]
    xtensa = ctx.actions.declare_file("qemu-system-xtensa")
    riscv32 = ctx.actions.declare_file("qemu-system-riscv32")
    roms = [ctx.actions.declare_file("pc-bios/" + name) for name in (
        "esp32-v3-rom.bin",
        "esp32-v3-rom-app.bin",
        "esp32c3-rom.bin",
    )]

    srcs = [
        ninja_files,
        toolchain_files,
        _src_files(ctx.attr._qemu_src),
        _src_files(ctx.attr._keycodemapdb_src),
        _src_files(ctx.attr._softfloat_src),
        _src_files(ctx.attr._testfloat_src),
        depset([deps.install]),
    ]
    ctx.actions.run_shell(
        inputs = depset(
            [ctx.file._qemu_script, deps.marker, py],
            transitive = srcs,
        ),
        outputs = [xtensa, riscv32] + roms,
        arguments = [
            ctx.file._qemu_script.path,
            py.path,
            cc.path,
            ar.path,
            target,
            ninja_path,
            _src_root(ctx.attr._qemu_src),
            _src_root(ctx.attr._keycodemapdb_src),
            _src_root(ctx.attr._softfloat_src),
            _src_root(ctx.attr._testfloat_src),
            deps.install.path,
            deps.marker.path,
            xtensa.path,
            riscv32.path,
        ] + [rom.path for rom in roms],
        command = "\"$1\" \"${@:2}\"",
        progress_message = "Building QEMU from source {}".format(ctx.label),
        mnemonic = "QemuBuild",
        use_default_shell_env = False,
    )
    return [
        DefaultInfo(files = depset([xtensa, riscv32] + roms)),
        OutputGroupInfo(
            xtensa = depset([xtensa]),
            riscv32 = depset([riscv32]),
            roms = depset(roms),
        ),
    ]

qemu = rule(
    implementation = _qemu_impl,
    fragments = ["cpp"],
    toolchains = [_CC_TOOLCHAIN, _NINJA_TOOLCHAIN, _PY_TOOLCHAIN],
    attrs = {
        "deps": attr.label(mandatory = True, providers = [QemuDepsInfo]),
        "_keycodemapdb_src": attr.label(default = Label("@qemu_keycodemapdb_src//:all")),
        "_qemu_script": attr.label(default = _QEMU_SCRIPT, allow_single_file = True),
        "_softfloat_src": attr.label(default = Label("@qemu_softfloat_src//:all")),
        "_testfloat_src": attr.label(default = Label("@qemu_testfloat_src//:all")),
        "_qemu_src": attr.label(default = Label("@qemu_src//:all")),
    },
    doc = "Builds QEMU from the pinned Espressif source; outputs qemu-system-xtensa and qemu-system-riscv32.",
)
