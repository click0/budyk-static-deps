#!/bin/sh
# SPDX-License-Identifier: BSD-3-Clause
#
# Build the static libraries of deps.txt for TARGET into PREFIX:
#
#   scripts/build.sh TARGET SRCDIR PREFIX
#
# TARGET as in scripts/target.sh; SRCDIR as scripts/fetch-sources.sh left
# it. PREFIX gets the layout of FreeBSD's packages under /usr/local, so a
# copy of it there, or CMAKE_PREFIX_PATH pointing at it, is found as the
# packages were:
#
#   include/yaml.h                 lib/libyaml.a
#   include/lua54/lua.h ...        lib/liblua-5.4.a
#   include/argon2.h               lib/libargon2.a
#   share/licenses/NAME/...        share/budyk-static-deps/BUILDINFO
#
# Each library is built from its own source list and flags, as its own
# Makefile would (Lua's `linux` or `bsd` target; Argon2's reference code,
# which FreeBSD's port builds too: its OPTTARGET=generic finds no opt.c),
# plus the hardening flags budyk's objects have. Objects and archives
# are deterministic: no paths of this machine in them, no timestamps.

# Word splitting of the flag lists ($CC $TFLAGS ...) is meant.
# shellcheck disable=SC2086
set -eu
TARGET=${1:?usage: build.sh TARGET SRCDIR PREFIX}
SRC=${2:?usage: build.sh TARGET SRCDIR PREFIX}
PREFIX=${3:?usage: build.sh TARGET SRCDIR PREFIX}
HERE=$(cd "$(dirname "$0")/.." && pwd)
export LC_ALL=C
. "$HERE/scripts/target.sh"
target_setup "$TARGET"

SRC=$(cd "$SRC" && pwd)
mkdir -p "$PREFIX"
PREFIX=$(cd "$PREFIX" && pwd)
W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
MAP="-ffile-prefix-map=$W/="

YAML_VER=$(dep_version libyaml)
LUA_VER=$(dep_version lua)
ARGON2_VER=$(dep_version argon2)
for d in "libyaml-$YAML_VER" "lua-$LUA_VER" "argon2-$ARGON2_VER"; do
    [ -f "$SRC/$d.tar.gz" ] || die "$SRC/$d.tar.gz missing: run scripts/fetch-sources.sh $SRC"
    tar -xzf "$SRC/$d.tar.gz" -C "$W"
done

# compile OBJDIR FLAGS SOURCE...: one object per source.
compile() {
    _out=$1 _flags=$2
    shift 2
    mkdir -p "$_out"
    for _s in "$@"; do
        _o=$_out/$(basename "${_s%.c}").o
        $CC $TFLAGS $_flags $HARDEN $MAP $EXTRA_CFLAGS -c "$_s" -o "$_o"
    done
}
# archive LIB OBJDIR: the objects in name order, no timestamps or owners.
archive() {
    rm -f "$1"
    $AR rcsD "$1" "$2"/*.o
}

mkdir -p "$PREFIX/include" "$PREFIX/lib" "$PREFIX/share/licenses" "$PREFIX/share/budyk-static-deps"

# --- libyaml -----------------------------------------------------------------
Y=$W/yaml-$YAML_VER
IFS=. read -r _ma _mi _pa <<EOF
$YAML_VER
EOF
YAML_FLAGS="-O2 -I$Y/include -DYAML_VERSION_MAJOR=$_ma -DYAML_VERSION_MINOR=$_mi -DYAML_VERSION_PATCH=$_pa -DYAML_VERSION_STRING=\"$YAML_VER\""
compile "$W/obj/yaml" "$YAML_FLAGS" "$Y"/src/*.c
archive "$PREFIX/lib/libyaml.a" "$W/obj/yaml"
cp "$Y/include/yaml.h" "$PREFIX/include/"
mkdir -p "$PREFIX/share/licenses/libyaml"
cp "$Y/License" "$PREFIX/share/licenses/libyaml/"

# --- Lua ---------------------------------------------------------------------
L=$W/lua-$LUA_VER
LUA_MM=$(echo "$LUA_VER" | cut -d. -f1-2)               # 5.4
LUA_DIR=lua$(echo "$LUA_MM" | tr -d .)                  # lua54
case "$OS" in
    linux) LUA_SYS="-DLUA_USE_LINUX" ;;
    freebsd) LUA_SYS="-DLUA_USE_POSIX -DLUA_USE_DLOPEN" ;;
esac
LUA_FLAGS="-std=gnu99 -O2 -DLUA_COMPAT_5_3 $LUA_SYS"
LUA_OBJS=$(sed -nE 's/^(CORE_O|LIB_O)=[[:space:]]*//p' "$L/src/Makefile")
[ -n "$LUA_OBJS" ] || die "no CORE_O / LIB_O in $L/src/Makefile"
LUA_SRCS=
for o in $LUA_OBJS; do LUA_SRCS="$LUA_SRCS $L/src/${o%.o}.c"; done
compile "$W/obj/lua" "$LUA_FLAGS" $LUA_SRCS
archive "$PREFIX/lib/liblua-$LUA_MM.a" "$W/obj/lua"
mkdir -p "$PREFIX/include/$LUA_DIR" "$PREFIX/share/licenses/lua"
for h in lua.h luaconf.h lualib.h lauxlib.h lua.hpp; do cp "$L/src/$h" "$PREFIX/include/$LUA_DIR/"; done
# Lua's licence is the comment that ends lua.h.
awk '/^\* Copyright \(C\)/ { f = 1 } f { sub(/^\* ?/, ""); if ($0 ~ /^\*+\/$/) exit; print }' \
    "$L/src/lua.h" > "$PREFIX/share/licenses/lua/LICENSE"
[ -s "$PREFIX/share/licenses/lua/LICENSE" ] || die "no licence found at the end of $L/src/lua.h"

# --- Argon2 ------------------------------------------------------------------
A=$W/phc-winner-argon2-$ARGON2_VER
ARGON2_FLAGS="-std=c89 -O3 -pthread -I$A/include -I$A/src"
ARGON2_SRCS=$(sed -nE 's/^SRC = //p' "$A/Makefile")
[ -n "$ARGON2_SRCS" ] || die "no SRC in $A/Makefile"
_srcs=
for s in $ARGON2_SRCS src/ref.c; do _srcs="$_srcs $A/$s"; done
compile "$W/obj/argon2" "$ARGON2_FLAGS" $_srcs
archive "$PREFIX/lib/libargon2.a" "$W/obj/argon2"
cp "$A/include/argon2.h" "$PREFIX/include/"
mkdir -p "$PREFIX/share/licenses/argon2"
cp "$A/LICENSE" "$PREFIX/share/licenses/argon2/"

# --- What this is ------------------------------------------------------------
{
    echo "target:    $TARGET"
    echo "compiler:  $($CC $TFLAGS --version 2>&1 | head -1)"
    [ -n "$TFLAGS" ] && echo "target flags: $(echo "$TFLAGS" | sed "s#--sysroot=[^ ]*#--sysroot=(FreeBSD $(cat "$FREEBSD_SYSROOT/.sysroot" 2>/dev/null || echo sysroot))#")"
    echo "hardening: $HARDEN"
    [ -n "$EXTRA_CFLAGS" ] && echo "extra:     $EXTRA_CFLAGS"
    echo
    grep -vE '^[[:space:]]*(#|$)' "$HERE/deps.txt" | awk '{ printf "%-8s %-9s sha256 %s\n", $1, $2, $3 }'
    echo
    echo "libyaml.a:      $(echo "$YAML_FLAGS" | sed "s#$W/##g")"
    echo "liblua-$LUA_MM.a: $(echo "$LUA_FLAGS" | sed "s#$W/##g")"
    echo "libargon2.a:    $(echo "$ARGON2_FLAGS" | sed "s#$W/##g") (reference code: src/ref.c)"
} > "$PREFIX/share/budyk-static-deps/BUILDINFO"

echo "$PREFIX: $TARGET"
ls -l "$PREFIX/lib"
