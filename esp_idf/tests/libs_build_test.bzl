"""Unit tests of libs_build_content on fixture flags in the arduino-esp32 4.0.0 format."""

load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")
load("//esp_idf/private:libs_build.bzl", "libs_build_content")

_FLAGS = {
    "includes": "-iwithprefixbefore esp_libc/platform_include -iwithprefixbefore freertos/config/include -iwithprefixbefore esp_common/include",
    "defines": "-DESP_PLATFORM -DIDF_VER=\\\"v6.1.1-dirty\\\" -DMBEDTLS_CONFIG_FILE=\\\"mbedtls/esp_config.h\\\"",
    "c_flags": "-march=rv32imac_zicsr_zifencei_zaamo_zalrsc -ffunction-sections -fdata-sections -std=gnu17",
    "cpp_flags": "-march=rv32imac_zicsr_zifencei_zaamo_zalrsc -ffunction-sections -std=gnu++2b -fno-rtti",
    "ld_flags": "-nostartfiles -Wl,--gc-sections -Wl,--wrap=esp_log_write -u app_main -u esp_system_include_startup_funcs",
    "ld_scripts": "-T esp32c6.rom.ld -T memory.ld -T sections.ld",
    "ld_libs": "-lriscv -lesp_system -lfreertos -lc -lm",
}

def _contains(env, content, part):
    asserts.true(env, part in content, "the BUILD content lacks %r:\n%s" % (part, content))

def _libs_build_test_impl(ctx):
    env = unittest.begin(ctx)
    content = libs_build_content("esp32c6", _FLAGS)
    for target in ["idf", "ld_scripts", "sdkconfig"]:
        _contains(env, content, 'name = "%s"' % target)

    # -iwithprefixbefore <dir> becomes an include directory of the package.
    _contains(env, content, '"include/freertos/config/include"')
    _contains(env, content, '"include/esp_common/include"')

    # A quoted define keeps its quotes as a copt.
    _contains(env, content, '"-DESP_PLATFORM"')
    _contains(env, content, '"-DIDF_VER=\\"v6.1.1-dirty\\""')

    # C and C++ flags stay apart.
    _contains(env, content, '"-std=gnu17"')
    _contains(env, content, '"-std=gnu++2b"')

    # -u and --wrap link flags are linkopts; the -T scripts are in :ld_scripts.
    _contains(env, content, '"-Wl,--wrap=esp_log_write"')
    _contains(env, content, '"-Wl,-u,app_main"')
    _contains(env, content, '"ld/sections.ld"')

    # The archives keep the ld_libs order.
    i, j = content.find('"lib/libesp_system.a"'), content.find('"lib/libfreertos.a"')
    asserts.true(env, i >= 0 and j > i, "lib/libesp_system.a must come before lib/libfreertos.a:\n" + content)
    return unittest.end(env)

libs_build_test = unittest.make(_libs_build_test_impl)
