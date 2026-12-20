#!/bin/bash
# Builds QEMU from the pinned Espressif source against the hermetic dependency
# prefix of qemu_deps.
#
# Usage: build_qemu.sh <py> <zig-cc> <zig-ar> <target> <ninja>
#                      <qemu_src> <keycodemapdb_src> <deps_dir> <deps_marker>
#                      <xtensa_out> <riscv32_out>
#
# Every argument is an exec-root-relative path ($PWD of the action is the exec
# root). The dependency prefix is copied into the action's tree and the install
# path its .pc files record (read from the marker qemu_deps wrote) is rewritten
# to the copy — the recorded path was only valid inside the qemu_deps action's
# sandbox. QEMU's configure runs with the hermetic Python, builds its own venv
# and installs the meson it vendors in its source; the compiler is the zig host
# toolchain of the exec configuration, the generator the pinned ninja of
# rules_foreign_cc. The build is
#   --target-list=xtensa-softmmu,riscv32-softmmu
# with SDL, audio, slirp, gtk, vnc and opengl off and no crypto backend (QEMU's
# crypto builds on glib's), and the produced binaries load only the host
# libc / libSystem of the zig target (on macOS also the system's libiconv,
# which macOS keeps outside libSystem — see build_deps.sh).
set -euo pipefail
set -x

py=$1 zig_cc=$2 zig_ar=$3 target=$4 ninja=$5
qemu_src=$6 keycodemapdb_src=$7 softfloat_src=$8 testfloat_src=$9
deps_dir=${10} deps_marker=${11} xtensa_out=${12} riscv32_out=${13}
shift 13
rom_outs="$@"

execroot=$PWD
py=$execroot/$py
qemu_src=$execroot/$qemu_src
keycodemapdb_src=$execroot/$keycodemapdb_src
softfloat_src=$execroot/$softfloat_src
testfloat_src=$execroot/$testfloat_src
work=$execroot/qemu_work
rm -rf "$work"
mkdir -p "$work/bin"

# zig cc takes no -cpp (meson's clang preprocessor probe passes it); drop it —
# the probe's other form (-x c -E) is what remains.
cat > "$work/bin/cc" <<EOF
#!/bin/bash
args=()
for a in "\$@"; do
  [ "\$a" = "-cpp" ] && continue
  # zig cc warns about its own internal -c when compiling to assembly (-S);
  # -Werror would turn that warning into a configure failure.
  [ "\$a" = "-Werror" ] && continue
  args+=("\$a")
done
# autoconf's cpp probes feed stdin ("-E -") with no language flag; zig cc
# rejects that unless -x c comes first.
n=\${#args[@]}
if [ "\$n" -ge 1 ] && [ "\${args[n-1]}" = "-" ]; then
  for a in "\${args[@]}"; do
    if [ "\$a" = "-E" ]; then
      args=("\${args[@]:0:n-1}" "-x" "c" "-")
      break
    fi
  done
fi
for a in "\$@"; do
  if [ "\$a" = "-Wl,--version" ]; then
    # meson classifies the linker from this probe; zig's own -Wl,--version
    # prints "zig ld ...", which meson does not know — answer as the lld zig
    # wraps. No real link passes --version.
    echo "LLD 19.1.0 (zig ld; compatible with GNU linkers)"
    exit 0
  fi
done
exec "$execroot/$zig_cc" -target $target "\${args[@]}"
EOF
cat > "$work/bin/ar" <<EOF
#!/bin/sh
exec "$execroot/$zig_ar" "\$@"
EOF
cat > "$work/bin/ranlib" <<EOF
#!/bin/sh
exec "$execroot/$zig_ar" s "\$@"
EOF
chmod +x "$work/bin/cc" "$work/bin/ar" "$work/bin/ranlib"

# The dependency prefix, with the .pc files' recorded install path rewritten to
# the copy.
cp -rL "$deps_dir" "$work/deps"
# The copy carries the read-only permissions of the action inputs.
chmod -R u+w "$work/deps"
old_prefix=$(cat "$deps_marker")
new_prefix=$(cd "$work/deps" && pwd)
find "$work/deps/lib/pkgconfig" -name '*.pc' 2>/dev/null | while read -r pc; do
  sed "s|$old_prefix|$new_prefix|g" "$pc" > "$pc.tmp" && mv "$pc.tmp" "$pc"
done
ln -sf pkgconf "$work/deps/bin/pkg-config" 2>/dev/null || true

ln -sf "$execroot/$ninja" "$work/bin/ninja"
export PATH="$work/bin:$new_prefix/bin:/usr/bin:/bin"
export CC="$work/bin/cc" AR="$work/bin/ar" RANLIB="$work/bin/ranlib"
# The same keep-system flags as the deps build (see build_deps.sh): pkgconf
# filters the prefix's own include/lib dirs, which is where everything lives.
cat > "$work/bin/pkgconf-keep" <<EOF
#!/bin/sh
exec "$work/deps/bin/pkgconf" --keep-system-cflags --keep-system-libs "\$@"
EOF
chmod +x "$work/bin/pkgconf-keep"
export PKG_CONFIG="$work/bin/pkgconf-keep"
export PKG_CONFIG_PATH="$new_prefix/lib/pkgconfig:$new_prefix/share/pkgconfig"
export PKG_CONFIG_LIBDIR="$new_prefix/lib/pkgconfig:$new_prefix/share/pkgconfig"
# QEMU's meson finds libfdt with cc.find_library, not pkg-config; configure
# clears the CFLAGS/LDFLAGS environment, so the paths go through its own
# extra-flags options.
# zig cc defines NDEBUG at -O2 and up; QEMU's osdep.h refuses it.
extra_cflags="-I$new_prefix/include -UNDEBUG"
extra_ldflags="-L$new_prefix/lib"

# The QEMU source and the keycodemapdb subproject QEMU's ui builds its keymaps
# from (the GitHub tag archive of QEMU's source carries no subproject content).
rm -rf "$work/src"
cp -rL "$qemu_src" "$work/src"
rm -rf "$work/src/subprojects/keycodemapdb"
cp -rL "$keycodemapdb_src" "$work/src/subprojects/keycodemapdb"
# The TCG floating-point test subprojects (tests/fp requires them when TCG is
# on): sources overlaid and QEMU's own packagefiles patches applied, so no
# wrap download is attempted.
rm -rf "$work/src/subprojects/berkeley-softfloat-3" "$work/src/subprojects/berkeley-testfloat-3"
cp -rL "$softfloat_src" "$work/src/subprojects/berkeley-softfloat-3"
cp -rL "$testfloat_src" "$work/src/subprojects/berkeley-testfloat-3"
cp -rL "$work/src/subprojects/packagefiles/berkeley-softfloat-3/." "$work/src/subprojects/berkeley-softfloat-3/"
cp -rL "$work/src/subprojects/packagefiles/berkeley-testfloat-3/." "$work/src/subprojects/berkeley-testfloat-3/"
rm -f "$work/src/subprojects/berkeley-softfloat-3.wrap" \
  "$work/src/subprojects/berkeley-testfloat-3.wrap"
# QEMU's meson resolves two libraries with bare cc.find_library calls, which
# search only the compiler's own directories; point both at the dependency
# prefix (everything in it is static, and -Dprefer_static=true makes meson
# resolve the pkg-config Requires.private transitive deps the final link needs).
for from_to in \
    "cc.find_library('fdt', required: fdt_opt == 'system')@cc.find_library('fdt', required: fdt_opt == 'system', dirs: [get_option('prefix') / 'lib'])" \
    "cc.find_library('gpg-error', required: true)@cc.find_library('gpg-error', required: true, dirs: [get_option('prefix') / 'lib'])"
do
  from=${from_to%%@*}
  to=${from_to#*@}
  sed "s|$from|$to|" "$work/src/meson.build" > "$work/src/meson.build.tmp" &&
    mv "$work/src/meson.build.tmp" "$work/src/meson.build"
done
# The fork wraps the slirp dependency in declare_dependency, which loses the
# not-found state of a disabled feature: slirp stays 'found', CONFIG_SLIRP
# turns on and the HMP slirp commands do not link. Guard the wrapper.
"$py" - "$work/src/meson.build" <<'PYEOF'
import sys

path = sys.argv[1]
s = open(path).read()
old = """  slirp = declare_dependency(dependencies: [slirp_dep],
                          compile_args: slirp_cflags,
                          version: slirp_dep.version())"""
new = """  if slirp_dep.found()
    slirp = declare_dependency(dependencies: [slirp_dep],
                            compile_args: slirp_cflags,
                            version: slirp_dep.version())
  endif"""
assert old in s, "slirp declare_dependency block not found"
open(path, "w").write(s.replace(old, new))
PYEOF

# The darwin host: zig's macOS libc ships no Apple framework headers, and QEMU
# requires CoreFoundation unconditionally there. Its only user is
# block/file-posix.c's host CD-ROM / block-device code, which is compiled only
# when IOKit's headers are found (HAVE_HOST_BLOCK_DEVICE) — never under zig — so
# both framework dependencies become empty. The frameworks QEMU probes as
# features (Cocoa, CoreAudio, Hypervisor, vmnet) are disabled outright. QEMU's
# ninja targets for the emulators run scripts/entitlement.sh, which calls the
# host's codesign, Rez and SetFile; the build takes the "-unsigned" binaries
# instead (zig's linker gives arm64 Mach-O its ad-hoc signature itself).
darwin_flags=()
exe_suffix=
case "$target" in
*macos* | *darwin*)
  "$py" - "$work/src/meson.build" <<'PYEOF'
import sys

path = sys.argv[1]
s = open(path).read()
for old, new in [
    ("  coref = dependency('appleframeworks', modules: 'CoreFoundation')\n",
     "  coref = []  # zig's macOS libc has no frameworks (esp_idf/qemu/build_qemu.sh)\n"),
    ("  iokit = dependency('appleframeworks', modules: 'IOKit', required: false)\n",
     "  iokit = []  # zig's macOS libc has no frameworks (esp_idf/qemu/build_qemu.sh)\n"),
]:
    assert old in s, "darwin framework dependency not found: " + old.strip()
    s = s.replace(old, new)
# A bare has_function is a link check against zig's libSystem.tbd and never
# sees the headers' availability attributes: strchrnul links but is macOS
# 15.4+, and below that the weak-linked call is null. With its header (and
# -Werror=unguarded-availability-new below) the probe answers for the
# deployment target, and QEMU falls back to its own qemu_strchrnul.
old = "config_host_data.set('HAVE_STRCHRNUL', cc.has_function('strchrnul'))\n"
new = ("config_host_data.set('HAVE_STRCHRNUL', cc.has_function('strchrnul',"
       " prefix: '#include <string.h>'))\n")
assert old in s, "strchrnul probe not found"
s = s.replace(old, new)
open(path, "w").write(s)
PYEOF
  # block/file-posix.c includes sys/mount.h only for the host block device
  # code (HAVE_HOST_BLOCK_DEVICE, off here), yet its Apple fstatfs() probe of
  # the file system type uses struct statfs unconditionally.
  "$py" - "$work/src/block/file-posix.c" <<'PYEOF'
import sys

path = sys.argv[1]
s = open(path).read()
old = "#include <sys/ioctl.h>\n#if defined(HAVE_HOST_BLOCK_DEVICE)\n"
new = ("#include <sys/ioctl.h>\n#include <sys/param.h>\n#include <sys/mount.h>\n"
       "#if defined(HAVE_HOST_BLOCK_DEVICE)\n")
assert s.count(old) == 1, "file-posix.c Apple include block not found"
open(path, "w").write(s.replace(old, new))
PYEOF
  # zig's macOS libc misses Apple's util.h, which chardev/char-pty.c includes
  # for openpty (the -serial pty backend); the functions are in zig's
  # libSystem.tbd, the declarations are Apple's.
  mkdir -p "$work/darwin-shim"
  cat > "$work/darwin-shim/util.h" <<'EOF'
#ifndef QEMU_DARWIN_SHIM_UTIL_H
#define QEMU_DARWIN_SHIM_UTIL_H
#include <sys/types.h>
#include <sys/ioctl.h>
#include <termios.h>
int openpty(int *, int *, char *, struct termios *, struct winsize *);
int forkpty(int *, char *, struct termios *, struct winsize *);
int login_tty(int);
#endif
EOF
  # Any call to an API newer than the deployment target is a build error, not
  # a null weak-linked call at run time.
  extra_cflags="$extra_cflags -I$work/darwin-shim -Werror=unguarded-availability-new"
  # QEMU's meson requires an Objective-C compiler on darwin and configure
  # would pick the host's clang off PATH; the zig wrapper takes its place. Its
  # only .m sources are Cocoa, CoreAudio and vmnet — all disabled — so it
  # compiles nothing. virtfs (9p) is on by default on darwin and needs Apple's
  # sys/xattr.h, which zig's libc lacks; the ESP machines have no 9p device.
  darwin_flags=(--objcc="$work/bin/cc" --disable-hvf --disable-cocoa
    --disable-coreaudio --disable-vmnet --disable-virtfs)
  exe_suffix=-unsigned
  ;;
esac

mkdir -p "$work/build"
cd "$work/build"
sh "$work/src/configure" \
  --prefix="$new_prefix" \
  --libdir=lib \
  --target-list=xtensa-softmmu,riscv32-softmmu \
  --disable-download \
  --disable-docs \
  --disable-werror \
  --disable-slirp \
  --disable-gnutls \
  --enable-gcrypt \
  -Dprefer_static=true \
  --disable-nettle \
  --disable-capstone \
  --disable-vnc \
  --disable-gtk \
  --disable-sdl \
  --disable-opengl \
  --disable-curses \
  --disable-tools \
  --disable-plugins \
  --disable-guest-agent \
  --audio-drv-list= \
  --python="$py" \
  ${darwin_flags[@]+"${darwin_flags[@]}"} \
  -Ddebug=true \
  --extra-cflags="$extra_cflags" \
  --extra-ldflags="$extra_ldflags" \
  > "$work/configure.log" 2>&1 || {
    tail -n 60 "$work/configure.log" >&2
    exit 1
  }

ninja "qemu-system-xtensa$exe_suffix" "qemu-system-riscv32$exe_suffix" \
  > "$work/build.log" 2>&1 || {
  # The failing step's errors first (ninja keeps building other steps after
  # it, so they are rarely in the tail), then the tail.
  grep -n -A6 -E '^FAILED:|error:' "$work/build.log" | head -n 120 >&2 || true
  tail -n 30 "$work/build.log" >&2
  exit 1
}

cp "qemu-system-xtensa$exe_suffix" "$execroot/$xtensa_out"
cp "qemu-system-riscv32$exe_suffix" "$execroot/$riscv32_out"
# The chip ROMs the machines load at boot (qemu_find_file's -L path).
for rom in $rom_outs; do
  mkdir -p "$execroot/$(dirname "$rom")"
  cp "$work/src/pc-bios/$(basename "$rom")" "$execroot/$rom"
done
