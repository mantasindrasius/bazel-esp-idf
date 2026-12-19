"""The BUILD file of an arduino-esp32 `<chip>-libs` package, generated from its `flags/*` files."""

def libs_build_content(chip, flags):
    """Returns the BUILD.bazel content of the `<chip>-libs` package repository.

    Args:
      chip: a key of CHIPS.
      flags: dict, file name under `flags/` (includes, defines, c_flags, cpp_flags, ld_flags,
        ld_scripts, ld_libs) → its content.

    Returns:
      The BUILD file: `:idf` (cc_library with the include dirs, defines, copts, `-u`/`--wrap` link
      flags and the archives in `ld_libs` order), `:ld_scripts` (the `-T` scripts), `:sdkconfig`.
    """

    # TODO(pr-6): implement.
    _ = (chip, flags)
    return ""
