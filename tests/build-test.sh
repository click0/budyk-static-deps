#!/bin/sh
# SPDX-License-Identifier: BSD-3-Clause
#
# Build tests/deps_test.c for TARGET against PREFIX (what build.sh made),
# linked statically, into OUT; on linux-amd64 run it, otherwise check
# with file(1) that it is a static binary for that system and machine (the
# CI runs it there, in a virtual machine):
#
#   tests/build-test.sh TARGET PREFIX OUT
#
# FREEBSD_SYSROOT as for build.sh.

# Word splitting of the flag lists is meant.
# shellcheck disable=SC2086
set -eu
TARGET=${1:?usage: build-test.sh TARGET PREFIX OUT}
PREFIX=${2:?usage: build-test.sh TARGET PREFIX OUT}
OUT=${3:?usage: build-test.sh TARGET PREFIX OUT}
HERE=$(cd "$(dirname "$0")/.." && pwd)
. "$HERE/scripts/target.sh"
target_setup "$TARGET"

LUA_VER=$(dep_version lua)
LUA_MM=$(echo "$LUA_VER" | cut -d. -f1-2)
LUA_DIR=lua$(echo "$LUA_MM" | tr -d .)

$CC $TFLAGS -std=c99 -O2 -Wall -Wextra -Werror \
    -DEXPECT_YAML_VERSION="\"$(dep_version libyaml)\"" \
    -DEXPECT_LUA_RELEASE="\"Lua $LUA_VER\"" \
    -I"$PREFIX/include" -I"$PREFIX/include/$LUA_DIR" \
    "$HERE/tests/deps_test.c" -o "$OUT" \
    $STATIC_LDFLAGS -L"$PREFIX/lib" -lyaml "-llua-$LUA_MM" -largon2 $SYSLIBS

case "$ARCH" in
    amd64) machine=x86-64 ;;
    aarch64) machine="ARM aarch64" ;;
esac
info=$(file -b "$OUT")
echo "$OUT: $info"
case "$info" in
    *"statically linked"*) ;;
    *) die "$OUT is not statically linked" ;;
esac
case "$info" in
    *"$machine"*) ;;
    *) die "$OUT is not for $machine" ;;
esac
if [ "$OS" = freebsd ]; then
    case "$info" in
        *"(FreeBSD)"*) ;;
        *) die "$OUT is not a FreeBSD binary" ;;
    esac
else
    "$OUT"
fi
