"""The BUILD file of an arduino-esp32 `<chip>-libs` package, generated from its `flags/*` files.

`libs_build_content` is pure: it turns the package's flag files into BUILD text, and
`//esp_idf/tests:libs_build_test` drives it with fixture flags. The repository rule
(`libs_repo.bzl`) reads the real `flags/*` after the download, resolves what exists on disk —
the include directories, the archive of every `-l` name, the flash-mode variant and the shipped
bootloader ELF — and passes the result through the optional arguments.
"""

# The flag files of a `<chip>-libs` package the generator reads.
FLAG_FILES = ("includes", "defines", "c_flags", "cpp_flags", "ld_flags", "ld_scripts", "ld_libs")

def _tokens(content):
    return content.split(" ")

def flag_values(tokens, flag):
    """The `<value>` of every `<flag> <value>` pair in `tokens`."""
    return [tokens[i + 1] for i, t in enumerate(tokens) if t == flag and i + 1 < len(tokens)]

def _dedup(names):
    out = []
    for n in names:
        if n not in out:
            out.append(n)
    return out

def _build_string(text):
    """`text` as a BUILD string literal. The package's flags carry the escapes a BUILD string
    needs (quoted defines are backslash-escaped in `flags/defines`), so they go in verbatim."""
    return '"' + text + '"'

def _list_literal(name, values):
    """`name = [...]` with one quoted value per line."""
    if not values:
        return name + " = []\n"
    return name + " = [\n" + "".join(["    " + _build_string(v) + ",\n" for v in values]) + "]\n"

def libs_build_content(chip, flags, shipped_includes = None, shipped_archives = None, flash = None):
    """Returns the BUILD.bazel content of the `<chip>-libs` package repository.

    Args:
      chip: a key of CHIPS.
      flags: dict, file name under `flags/` (the entries of FLAG_FILES) → its content.
      shipped_includes: optional list of the include directories the package ships; None keeps
        every `-iwithprefixbefore` directory of `flags/includes` (the unit test's fixtures).
      shipped_archives: optional dict, `-l` name → the archive path the package ships for it;
        names it does not cover stay `-l<name>` (the toolchain's own libraries, resolved through
        the compiler's search path, like the package's own recipe does). None maps every name to
        `lib/lib<name>.a`.
      flash: optional struct with the esptool flash settings the package's sdkconfig selects
        (`mode`, `freq`, `size`, `bootloader_elf`); it selects the `<mode>_qspi` variant (its
        `libspi_flash.a` and `include/sdkconfig.h`) and the shipped bootloader. None omits both.

    Returns:
      The BUILD file: `:idf` (cc_library with the include dirs, defines, copts, `-u`/`--wrap`
      link flags and the archives in `ld_libs` order), `:ld_scripts` (the `-T` scripts),
      `:sdkconfig`, and — with `flash` — `:bootloader_elf` and the package's flash settings.
    """
    variant = flash.mode + "_qspi" if flash != None else None

    # flags/includes: -iwithprefixbefore <dir> is an include directory of the package (relative to
    # its root, where include/ sits); directories the package does not ship are dropped. The
    # flash-mode variant adds the shipped sdkconfig.h of the selected mode.
    inc_dirs = flag_values(_tokens(flags["includes"]), "-iwithprefixbefore")
    if shipped_includes != None:
        inc_dirs = [d for d in inc_dirs if d in shipped_includes]
    includes = ["include/" + d for d in inc_dirs]
    if variant != None:
        includes.append(variant + "/include")

    # flags/defines: every token verbatim as a copt — the quoted ones keep their escapes, which a
    # cc_library's `defines` would lose to Bazel's shell tokenization. The unquoted ones also go
    # into `defines`, which propagates them to everything that depends on the package.
    define_tokens = _tokens(flags["defines"])
    defines = [t[len("-D"):] for t in define_tokens if '"' not in t]

    # flags/c_flags and flags/cpp_flags stay apart: copts and cxxopts (a C++ compile gets both,
    # cxxopts last, so the C++ -std wins over the C one). The tokens go in raw — the BUILD
    # emitter quotes every list entry once.
    copts = define_tokens + _tokens(flags["c_flags"])
    cxxopts = _tokens(flags["cpp_flags"])

    # flags/ld_flags: `-u <sym>` becomes `-Wl,-u,<sym>` (one linkopt per anchor); everything else
    # verbatim — the driver flags, the --wrap pairs and the whole-archive markers.
    ld_flags = []
    toks = _tokens(flags["ld_flags"])
    skip = False
    for i in range(len(toks)):
        if skip:
            skip = False
            continue
        if toks[i] == "-u" and i + 1 < len(toks):
            ld_flags.append("-Wl,-u," + toks[i + 1])
            skip = True
        else:
            ld_flags.append(toks[i])

    # flags/ld_scripts: the -T scripts, in its order, as the package paths the linkopts reference.
    ld_scripts = ["ld/" + s for s in flag_values(_tokens(flags["ld_scripts"]), "-T")]

    # flags/ld_libs: the archives in its order (first occurrence of every -l name). Names the
    # package ships no archive for stay -l<name>: the toolchain's own libraries (-lgcc -lc -lm
    # -lstdc++), resolved through the compiler's search path like the package's own recipe does.
    archives = []
    ld_tail = []
    for n in _dedup([t[2:] for t in _tokens(flags["ld_libs"]) if t.startswith("-l")]):
        if shipped_archives == None:
            archives.append("lib/lib" + n + ".a")
        elif n in shipped_archives:
            archives.append(shipped_archives[n])
        else:
            ld_tail.append("-l" + n)

    lib_globs = '["lib/*.a"'
    hdr_globs = '["include/**/*.h"'
    if variant != None:
        lib_globs += ', "' + variant + '/libspi_flash.a"'
        hdr_globs += ', "' + variant + '/include/*.h"'
    lib_globs += "]"
    hdr_globs += "]"

    parts = [
        'load("@rules_cc//cc:cc_import.bzl", "cc_import")\n' +
        'load("@rules_cc//cc:cc_library.bzl", "cc_library")\n\n',
    ]
    if flash != None:
        parts += [
            'load("@bazel_esp_idf//esp_idf/private:libs_settings.bzl", "esp_idf_libs_settings")\n\n',
        ]
    parts += [
        'package(default_visibility = ["//visibility:public"])\n\n',
        "_LIBS = glob(\n    " + lib_globs + ",\n    allow_empty = False,\n)\n\n",
        '[cc_import(\n    name = lib.split("/")[-1][len("lib"):-len(".a")],\n' +
        "    static_library = lib,\n) for lib in _LIBS]\n\n",
        '_DEPS = [":" + lib.split("/")[-1][len("lib"):-len(".a")] for lib in _LIBS]\n\n',
        _list_literal("_INCLUDES", includes),
        _list_literal("_DEFINES", defines),
        _list_literal("_COPTS", copts),
        _list_literal("_CXXOPTS", cxxopts),
        _list_literal("_LD_FLAGS", ld_flags),
        _list_literal("_LD_SCRIPTS", ld_scripts),
        _list_literal("_ARCHIVES", archives),
        _list_literal("_LD_TAIL", ld_tail),
        'filegroup(\n    name = "libs",\n    srcs = _LIBS,\n)\n\n',
        'filegroup(\n    name = "ld_scripts",\n    srcs = _LD_SCRIPTS,\n)\n\n',
        'filegroup(\n    name = "sdkconfig",\n    srcs = ["sdkconfig"],\n)\n\n',
        # The package's own flag files, for the response files (@file) that carry the compile
        # flags to the app's own sources (see esp_idf/private/prebuilt_build.bzl).
        'filegroup(\n    name = "c_flags",\n    srcs = ["flags/c_flags"],\n)\n\n',
        'filegroup(\n    name = "cpp_flags",\n    srcs = ["flags/cpp_flags"],\n)\n\n',
        'filegroup(\n    name = "defines",\n    srcs = ["flags/defines"],\n)\n\n',
    ]
    if flash != None:
        parts += [
            'filegroup(\n    name = "bootloader_elf",\n    srcs = [' +
            _build_string(flash.bootloader_elf) + "],\n)\n\n",
            'esp_idf_libs_settings(\n    name = "settings",\n    chip = ' +
            _build_string(chip) +
            ",\n    flash_freq = " + _build_string(flash.freq) +
            ",\n    flash_mode = " + _build_string(flash.mode) +
            ",\n    flash_size = " + _build_string(flash.size) + ",\n)\n\n",
        ]
    parts += [
        # The link group carries every archive the package ships: the ld_libs ones in its
        # order, then the rest of the glob (a package such as esp32c6's ships the Zigbee
        # stack as variant archives no -l name covers, and its archives reference each
        # other across the set — ezb_* core members resolve members of the esp-zigbee
        # archives that pull them, whichever glob order puts first). A --start-group lets
        # the linker rescan until every reference resolves; listing the archives twice
        # (here and through deps) is a rescan, not a duplicate definition.
        "_GROUP = _ARCHIVES + [lib for lib in _LIBS if lib not in _ARCHIVES]\n\n",
        "cc_library(\n" +
        '    name = "idf",\n' +
        "    hdrs = glob(\n        " + hdr_globs + ",\n        allow_empty = False,\n    ),\n" +
        "    includes = _INCLUDES,\n" +
        "    defines = _DEFINES,\n" +
        "    deps = _DEPS,\n" +
        "    copts = _COPTS,\n" +
        "    cxxopts = _CXXOPTS,\n" +
        "    data = _GROUP + _LD_SCRIPTS,\n" +
        '    linkopts = _LD_FLAGS + ["-T$(execpath %s)" % s for s in _LD_SCRIPTS] + [\n' +
        '        "-Wl,--start-group",\n' +
        '    ] + ["$(location %s)" % a for a in _GROUP] + _LD_TAIL + [\n' +
        '        "-Wl,--end-group",\n' +
        "    ],\n" +
        ")\n",
    ]
    return "".join(parts)
