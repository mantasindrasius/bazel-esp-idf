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
# libc / libSystem of the zig target.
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
  -Ddebug=true \
  --extra-cflags="$extra_cflags" \
  --extra-ldflags="$extra_ldflags" \
  > "$work/configure.log" 2>&1 || {
    tail -n 60 "$work/configure.log" >&2
    exit 1
  }

ninja qemu-system-xtensa qemu-system-riscv32 > "$work/build.log" 2>&1 || {
  tail -n 60 "$work/build.log" >&2
  exit 1
}

cp qemu-system-xtensa "$execroot/$xtensa_out"
cp qemu-system-riscv32 "$execroot/$riscv32_out"
# The chip ROMs the machines load at boot (qemu_find_file's -L path).
for rom in $rom_outs; do
  mkdir -p "$execroot/$(dirname "$rom")"
  cp "$work/src/pc-bios/$(basename "$rom")" "$execroot/$rom"
done
