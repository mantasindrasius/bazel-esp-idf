"""Public rules of bazel_esp_idf."""

load("//esp_idf/private:flash.bzl", "esp_idf_flash", "esp_idf_monitor")
load("//esp_idf/private:project.bzl", "esp_idf_project_tree")
load("//esp_idf/private:qemu_test.bzl", _esp_idf_qemu_test = "esp_idf_qemu_test")
load("//esp_idf/private:source_build.bzl", "esp_idf_firmware_info", "esp_idf_source_build", "sdkconfig_target_check")
load("//esp_idf/private:toolchain_bundle.bzl", "esp_idf_toolchain_bundle")

esp_idf_qemu_test = _esp_idf_qemu_test

def esp_idf_firmware(name, chip, srcs, sdkconfig = None, visibility = None, tags = None):
    """ESP-IDF firmware for `chip`, built from `srcs` (the "main" component).

    With `sdkconfig` (a project sdkconfig defaults file) the firmware takes the source path: ESP-IDF
    v6.1.1's own CMake build. Generates `:<name>` (EspIdfFirmwareInfo; DefaultInfo = the .bin
    files), `:<name>.elf`, and the `bazel run` targets `:<name>.flash` and
    `:<name>.monitor`.
    """
    if sdkconfig == None:
        fail("esp_idf_firmware: 'sdkconfig' is required: the source path builds ESP-IDF from a " +
             "project sdkconfig defaults file. The prebuilt path is not available yet.")

    bundle = name + "_toolchain_bundle"
    tree = name + "_project_tree"
    check = name + "_sdkconfig_check"
    build = name + "_build"

    esp_idf_toolchain_bundle(name = bundle, chip = chip, tags = tags)
    esp_idf_project_tree(
        name = tree,
        chip = chip,
        project_name = name,
        sdkconfig = sdkconfig,
        srcs = srcs,
        tags = tags,
    )
    sdkconfig_target_check(name = check, chip = chip, sdkconfig = sdkconfig, tags = tags)
    esp_idf_source_build(
        name = build,
        chip = chip,
        project = native.package_relative_label(tree),
        project_name = name,
        sdkconfig_check = native.package_relative_label(check),
        toolchain_bundle = native.package_relative_label(bundle),
        tags = tags,
    )
    esp_idf_firmware_info(
        name = name,
        build = native.package_relative_label(build),
        chip = chip,
        project_name = name,
        visibility = visibility,
        tags = tags,
    )
    native.filegroup(
        name = name + ".elf",
        srcs = [":" + name],
        output_group = "elf",
        visibility = visibility,
        tags = tags,
    )
    esp_idf_flash(
        name = name + ".flash",
        firmware = ":" + name,
        visibility = visibility,
        tags = tags,
    )
    esp_idf_monitor(
        name = name + ".monitor",
        firmware = ":" + name,
        toolchain_bundle = ":" + bundle,
        visibility = visibility,
        tags = tags,
    )
