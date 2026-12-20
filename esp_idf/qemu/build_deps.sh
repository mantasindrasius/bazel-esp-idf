#!/bin/bash
# Builds QEMU's hermetic dependencies into one install prefix.
#
# Usage: build_deps.sh <py> <zig-cc> <zig-ar> <target> <ninja>
#                      <qemu_src> <glib_src> <zlib_src> <libffi_src> <pcre2_src>
#                      <pixman_src> <pkgconf_src> <dtc_src> <gvdb_src> <libintl_src>
#                      <libgcrypt_src> <libgpgerror_src> <make>
#                      <install_dir_out> <marker_out>
#
# Every argument is an exec-root-relative path ($PWD of the action is the exec
# root). The sources are the pinned repositories of esp_idf/qemu/sources.bzl;
# meson is the wheel QEMU vendors in its own source. The install prefix is the
# rule's directory output; the marker file records the absolute path the
# generated .pc files embed (only valid inside this action's sandbox — the
# QEMU action rewrites it, see build_qemu.sh).
set -euo pipefail

execroot=$PWD
py=$1 zig_cc=$2 zig_ar=$3 target=$4 ninja=$5 make=${6}
qemu_src=$7 glib_src=$8 zlib_src=$9 libffi_src=${10} pcre2_src=${11}
pixman_src=${12} pkgconf_src=${13} dtc_src=${14} gvdb_src=${15} libintl_src=${16}
libgcrypt_src=${17} libgpgerror_src=${18}
install_out=${19} marker_out=${20}
py=$execroot/$py
make=$execroot/$make

work=$execroot/deps_work
install=$execroot/$install_out
rm -rf "$work"
mkdir -p "$work" "$install"

# The zig host compiler, with the target of the exec configuration baked in.
# zig cc takes no -cpp (meson's clang preprocessor probe passes it); drop it —
# the probe's other form (-x c -E) is what remains.
cat > "$work/cc" <<EOF
#!/bin/bash
args=()
for a in "\$@"; do
  [ "\$a" = "-cpp" ] && continue
  # zig's lld is the only linker here and links single-module by default; the
  # darwin probes of libgpg-error/libgcrypt's configure and of meson pass
  # -single_module, which zig cc rejects outright.
  [ "\$a" = "-single_module" ] && continue
  [ "\$a" = "-Wl,-single_module" ] && continue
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
exec "$PWD/$zig_cc" -target $target "\${args[@]}"
EOF
cat > "$work/ar" <<EOF
#!/bin/sh
exec "$PWD/$zig_ar" "\$@"
EOF
cat > "$work/ranlib" <<EOF
#!/bin/sh
exec "$PWD/$zig_ar" s "\$@"
EOF
chmod +x "$work/cc" "$work/ar" "$work/ranlib"

# pkgconf (built below) is the pkg-config of every meson setup here and of
# QEMU's configure. The ninja of rules_foreign_cc is the generator.
ln -sf "$PWD/$ninja" "$work/ninja"
ln -sf "$make" "$work/make"
export PATH="$work:$install/bin:/usr/bin:/bin"
export CC="$work/cc" AR="$work/ar" RANLIB="$work/ranlib"
install_abs=$(cd "$install" && pwd)
export PKG_CONFIG_PATH="$install_abs/lib/pkgconfig:$install_abs/share/pkgconfig"
export PKG_CONFIG_LIBDIR="$install_abs/lib/pkgconfig:$install_abs/share/pkgconfig"

# meson, from the wheel QEMU vendors in its own source (python/wheels/).
"$py" -m zipfile -e "$execroot/$qemu_src/python/wheels/"meson-*.whl "$work/meson"
export PYTHONPATH="$work/meson"
meson() { "$py" -m mesonbuild.mesonmain "$@"; }

# A source tree copied out of the (symlinked) action inputs, so overlays can
# edit it and out-of-tree builds stay clean.
tree() { # tree <src> <name>
  rm -rf "$work/$2"
  cp -rL "$execroot/$1" "$work/$2"
}

build() { # build <name> [extra meson options...]
  local name=$1
  shift
  # --libdir=lib: without it, Debian-derivative hosts split the install into
  # lib/<multiarch>, away from the pkg-config search path.
  meson setup "$work/$name/build" "$work/$name" --prefix="$install" \
    --libdir=lib --default-library=static --buildtype=release "$@"
  meson compile -C "$work/$name/build"
  meson install -C "$work/$name/build" --quiet
}

# --- pkgconf: the pkg-config of the builds below ----------------------------------
tree "$pkgconf_src" pkgconf
build pkgconf
# pkgconf filters -I/-L entries that are the prefix's own include/lib dirs
# (pkgconf treats them as the "default" paths of the prefix); everything here
# lives in exactly those, so restore them for every lookup.
cat > "$work/pkgconf-keep" <<EOF
#!/bin/sh
exec "$install/bin/pkgconf" --keep-system-cflags --keep-system-libs "\$@"
EOF
chmod +x "$work/pkgconf-keep"
# A self-locating script (a symlink would dangle outside this sandbox): the
# QEMU action runs this copy through its own tree.
cat > "$install/bin/pkg-config" <<EOF
#!/bin/sh
exec "$(dirname "\$0")"/pkgconf --keep-system-cflags --keep-system-libs "\$@"
EOF
chmod +x "$install/bin/pkg-config"
export PKG_CONFIG="$work/pkgconf-keep"

# --- zlib (the meson build of wrapdb's 1.3.1-1 patch) -----------------------------
tree "$zlib_src" zlib
build zlib -Dtests=disabled

# --- libffi (gstreamer's meson port; glib needs it through pkg-config) ------------
tree "$libffi_src" libffi
build libffi
# The port installs no libffi.pc; write the one pkg-config lookups need.
mkdir -p "$install/lib/pkgconfig"
cat > "$install/lib/pkgconfig/libffi.pc" <<EOF
prefix=$install_abs
libdir=\${prefix}/lib
includedir=\${prefix}/include

Name: libffi
Description: Library supporting Foreign Function Interfaces
Version: 3.4
Libs: -L\${libdir} -lffi
Cflags: -I\${includedir}
EOF

# --- pixman -----------------------------------------------------------------------
tree "$pixman_src" pixman
build pixman -Dtests=disabled -Ddemos=disabled

# --- dtc: libfdt, which QEMU's meson finds with cc.find_library('fdt') ------------
# Compiled directly (dtc's own meson build names its shared and static library
# identically and fails); libfdt is ten .c files and a header directory.
tree "$dtc_src" dtc
(
  mkdir -p "$work/libfdt" "$install/include"
  cd "$work/libfdt"
  for f in "$work/dtc/libfdt/"*.c; do
    "$work/cc" -O2 -I"$work/dtc/libfdt" -c "$f"
  done
  "$work/ar" rcs libfdt.a *.o
  "$work/ranlib" libfdt.a
  cp libfdt.a "$install/lib/libfdt.a"
  cp "$work/dtc/libfdt/fdt.h" "$work/dtc/libfdt/libfdt.h" "$work/dtc/libfdt/libfdt_env.h" "$install/include/"
)

# --- libgpg-error and libgcrypt (autotools; the Espressif fork's esp32 machine
# --- uses gcrypt for its flash encryption, AES and RSA) ---------------------------
autotools() { # autotools <name> [extra configure flags...]
  local name=$1
  shift
  (
    cd "$work/$name"
    CC="$work/cc" AR="$work/ar" RANLIB="$work/ranlib" \
      sh ./configure --prefix="$install" --libdir="$install/lib" \
      --disable-shared --enable-static --disable-doc "$@"
    # getconf, not nproc: macOS has no nproc on this PATH (/usr/bin:/bin).
    make -j"$(getconf _NPROCESSORS_ONLN)"
    make install
  )
}

tree "$libgpgerror_src" libgpg-error
autotools libgpg-error --disable-nls --disable-languages

# The RNG's jitter entropy collector insists on -O0, where zig cc's Debug
# mode references __ubsan handlers its own runtime does not provide — so the
# collector is dropped and the -O0 recompile of its module is disabled. The
# esp32 machine uses gcrypt's ciphers and hashes; its RNG paths never run.
tree "$libgcrypt_src" libgcrypt
autotools libgcrypt --with-gpg-error-prefix="$install" --disable-nls \
  --disable-jent-support --disable-O-flag-munging

# --- glib (pcre2, gvdb and proxy-libintl are its own meson subprojects) -----------
tree "$glib_src" glib
rm -rf "$work/glib/subprojects/gvdb"
cp -rL "$execroot/$gvdb_src" "$work/glib/subprojects/gvdb"
rm -rf "$work/glib/subprojects/pcre2-10.44"
cp -rL "$execroot/$pcre2_src" "$work/glib/subprojects/pcre2-10.44"
# The pcre2 patch is already applied to the pinned source; drop the wrap's
# patch lines so meson uses the provided directory instead of fetching the
# patch from wrapdb (the [provide] mapping stays).
sed '/^patch_/d; /^wrapdb_version/d' "$work/glib/subprojects/pcre2.wrap" \
  > "$work/glib/subprojects/pcre2.wrap.tmp" \
  && mv "$work/glib/subprojects/pcre2.wrap.tmp" "$work/glib/subprojects/pcre2.wrap"
rm -f "$work/glib/subprojects/libffi.wrap" "$work/glib/subprojects/zlib.wrap"
rm -rf "$work/glib/subprojects/proxy-libintl"
cp -rL "$execroot/$libintl_src" "$work/glib/subprojects/proxy-libintl"
# On darwin glib enables Objective-C (add_languages('objc')) to probe and build
# its Carbon/Cocoa support. There is no hermetic objc compiler here: meson
# would pick the host's clang off PATH, compile glib/gosxutils.m with it and
# link glib's executables with it against the host SDK's frameworks. QEMU's
# glib use needs neither Carbon nor Cocoa, so the whole block is skipped —
# glib_have_carbon / glib_have_cocoa keep their false defaults everywhere and
# no objc compiler is ever looked up.
"$py" - "$work/glib/meson.build" <<'PYEOF'
import sys

path = sys.argv[1]
s = open(path).read()
old = "if host_system == 'darwin'\n  add_languages('objc', native: false, required: true)\n"
new = ("if false  # no hermetic objc compiler (esp_idf/qemu/build_deps.sh)\n"
       "  add_languages('objc', native: false, required: true)\n")
assert old in s, "glib's darwin objc block not found"
open(path, "w").write(s.replace(old, new))
PYEOF
# zig's macOS libc misses a few Apple headers glib's gio needs (see below);
# they are darwin-only — on Linux the real libc headers must not be shadowed.
glib_args=(-Dselinux=disabled -Dlibmount=disabled -Dlibelf=disabled \
  -Ddtrace=disabled -Dsystemtap=disabled -Dsysprof=disabled \
  -Ddocumentation=false -Dman-pages=disabled -Dtests=false \
  -Dinstalled_tests=false -Dintrospection=disabled -Dglib_debug=disabled \
  -Dnls=disabled -Dxattr=false)
case "$target" in
*macos* | *darwin*)
  # zig's macOS libc ships sys/attr.h but not Apple's sys/xattr.h, so glib's
  # getxattr probe fails and meson errors out; QEMU uses no gio xattrs.
  # It also misses Apple's arpa/nameser.h and resolv.h, which glib's gio
  # includes through gnetworking.h; the resolver symbols themselves
  # (res_query, dn_expand, dn_skipname) are in zig's libSystem.tbd. glib
  # carries the nameser definitions it needs for platforms without the
  # header (its __BIONIC__ fallback in gio/gthreadedresolver.c) — the shim
  # reuses exactly that block, so gio gets the API it was written against.
  mkdir -p "$work/darwin-shim/arpa"
  {
    echo '#ifndef QEMU_DARWIN_SHIM_ARPA_NAMESER_H'
    echo '#define QEMU_DARWIN_SHIM_ARPA_NAMESER_H'
    echo '#include <sys/types.h>'
    echo '#include <stdint.h>'
    # The block between glib's __BIONIC__ guard and its #endif, guards stripped.
    awk '/#if defined __BIONIC__/ {copy = 1; next}
         /#endif \/\* __BIONIC__ \*\// {copy = 0}
         copy' "$work/glib/gio/gthreadedresolver.c"
    echo '#endif'
  } > "$work/darwin-shim/arpa/nameser.h"
  cat > "$work/darwin-shim/arpa/nameser_compat.h" <<'EOF'
#ifndef QEMU_DARWIN_SHIM_ARPA_NAMESER_COMPAT_H
#define QEMU_DARWIN_SHIM_ARPA_NAMESER_COMPAT_H
#endif
EOF
  cat > "$work/darwin-shim/resolv.h" <<'EOF'
#ifndef QEMU_DARWIN_SHIM_RESOLV_H
#define QEMU_DARWIN_SHIM_RESOLV_H
#include <sys/types.h>
/* The declarations of Apple's resolv.h that glib's gio probes and uses; the
 * symbols are in zig's libSystem.tbd (libresolv re-export). gio declares
 * dn_expand and res_query itself, identically (gio/gthreadedresolver.c). */
int res_query(const char *, int, int, u_char *, int);
int res_search(const char *, int, int, u_char *, int);
int dn_comp(const char *, u_char *, int, u_char **, u_char **);
int dn_expand(const u_char *, const u_char *, const u_char *, char *, int);
#endif
EOF
  # Nor Apple's fstab.h: without it glib finds no mount-table implementation
  # (gio/gunixmounts.c needs HAVE_FSTAB_H next to getfsstat and sys/mount.h,
  # which zig's libc does have). The functions are in zig's libSystem.tbd; the
  # declarations and struct layout are Apple's.
  cat > "$work/darwin-shim/fstab.h" <<'EOF'
#ifndef QEMU_DARWIN_SHIM_FSTAB_H
#define QEMU_DARWIN_SHIM_FSTAB_H
#define _PATH_FSTAB "/etc/fstab"
#define FSTAB "/etc/fstab"
#define FSTAB_RW "rw"
#define FSTAB_RQ "rq"
#define FSTAB_RO "ro"
#define FSTAB_SW "sw"
#define FSTAB_XX "xx"
struct fstab {
  char *fs_spec;
  char *fs_file;
  char *fs_vfstype;
  char *fs_mntops;
  char *fs_type;
  int fs_freq;
  int fs_passno;
};
struct fstab *getfsent(void);
struct fstab *getfsspec(const char *);
struct fstab *getfsfile(const char *);
int setfsent(void);
void endfsent(void);
#endif
EOF
  # Nor a link stub for iconv: macOS keeps it outside libSystem, in
  # /usr/lib/libiconv.2.dylib, and zig ships only libSystem.tbd. glib links
  # -liconv (g_convert), and QEMU inherits it through glib's .pc. The stub
  # names Apple's install name, version and public iconv API (iconv.h), the
  # same kind of text stub as zig's libSystem.tbd: the build reads nothing from
  # the host, and the binaries load the system's iconv at run time — as on
  # Linux, where iconv is part of the host glibc. It sits in the prefix's lib/
  # so the QEMU action's -L finds it too.
  cat > "$install/lib/libiconv.tbd" <<'EOF'
--- !tapi-tbd
tbd-version:     4
targets:         [ arm64-macos, x86_64-macos ]
install-name:    '/usr/lib/libiconv.2.dylib'
current-version: 7
compatibility-version: 7
exports:
  - targets:         [ arm64-macos, x86_64-macos ]
    symbols:         [ ___iconv, ___iconv_free_list, ___iconv_get_list,
                       __libiconv_version, _iconv, _iconv_canonicalize,
                       _iconv_close, _iconv_open, _iconv_open_into, _iconvctl,
                       _iconvlist, _libiconv_set_relocation_prefix ]
...
EOF
  # glib probes its functions with a bare cc.has_function, a link check
  # against zig's libSystem.tbd that never sees the headers' availability
  # attributes. pipe2 links but is macOS 27.0+ in the headers: below that the
  # weak-linked symbol is null and glib's g_unix_open_pipe (GMainContext's
  # wakeup pipe) would crash. It is dropped from the probes, so glib uses its
  # pipe + fcntl path. -Werror=unguarded-availability-new turns any other such
  # call into a build error instead of a run-time crash.
  "$py" - "$work/glib/meson.build" <<'PYEOF'
import sys

path = sys.argv[1]
s = open(path).read()
old = "  'pipe2',\n"
assert s.count(old) == 1, "glib's pipe2 function probe not found"
open(path, "w").write(s.replace(old, ""))
PYEOF
  glib_args+=(-Dc_args="-I$work/darwin-shim -Werror=unguarded-availability-new"
    -Dc_link_args=-L"$install_abs/lib")
  ;;
esac
build glib "${glib_args[@]}"

# The absolute install path the .pc files embed; the QEMU action's rewrite
# reads it from the marker.
printf '%s' "$install_abs" > "$marker_out"
