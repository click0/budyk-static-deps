#!/bin/sh
# SPDX-License-Identifier: BSD-3-Clause
#
# Make a FreeBSD sysroot on a Linux host to cross-compile the libraries:
#
#   scripts/freebsd-sysroot.sh VERSION ARCH DIR
#
# VERSION is a FreeBSD release (14.4, 15.1, ...), ARCH amd64 or aarch64.
# DIR gets the release's headers and libraries (/usr/include, /usr/lib and
# /lib of base.txz): enough to compile the libraries and to link the test
# program statically. No packages: the libraries are what is built here.
#
# base.txz is checked against the release's MANIFEST. A DIR already made
# for the same VERSION and ARCH is left as it is. FREEBSD_DIST overrides
# the release directory (a mirror, or ftp-archive.freebsd.org's
# old-releases for a release past its end of life).
#
# The base part of budyk's cmake/toolchains/freebsd-sysroot.sh.
#
# Needs curl, GNU tar with xz and sha256sum.

set -eu
VER=${1:?usage: freebsd-sysroot.sh VERSION ARCH DIR}
ARCH=${2:?usage: freebsd-sysroot.sh VERSION ARCH DIR}
DIR=${3:?usage: freebsd-sysroot.sh VERSION ARCH DIR}

case "$ARCH" in
    amd64)   DISTARCH=amd64 ;;
    aarch64) DISTARCH=arm64/aarch64 ;;
    *) echo "freebsd-sysroot.sh: ARCH is amd64 or aarch64, not '$ARCH'" >&2; exit 2 ;;
esac
case "$VER" in
    [0-9]*.[0-9]*) ;;
    *) echo "freebsd-sysroot.sh: VERSION is a release such as 14.4, not '$VER'" >&2; exit 2 ;;
esac
DIST=${FREEBSD_DIST:-https://download.freebsd.org/releases/$DISTARCH/$VER-RELEASE}

mkdir -p "$DIR"
DIR=$(cd "$DIR" && pwd)
if [ "$(cat "$DIR/.sysroot" 2>/dev/null)" = "$VER $ARCH" ]; then
    echo "$DIR: FreeBSD $VER $ARCH sysroot already there"
    exit 0
fi
DL=$(mktemp -d)
trap 'rm -rf "$DL"' EXIT
fetch() { curl -fsSL --retry 3 -o "$2" "$1"; }

echo "base.txz of FreeBSD $VER $ARCH"
fetch "$DIST/MANIFEST" "$DL/MANIFEST"
fetch "$DIST/base.txz" "$DL/base.txz"
want=$(awk '$1 == "base.txz" { print $2 }' "$DL/MANIFEST")
have=$(sha256sum "$DL/base.txz" | cut -c1-64)
if [ -z "$want" ] || [ "$want" != "$have" ]; then
    echo "freebsd-sysroot.sh: base.txz has sha256 $have, its MANIFEST says '$want'" >&2
    exit 1
fi
tar --warning=no-unknown-keyword --no-same-owner -xJf "$DL/base.txz" -C "$DIR" \
    --exclude=./usr/lib/debug --exclude=./usr/lib/clang \
    ./usr/include ./usr/lib ./lib

echo "$VER $ARCH" > "$DIR/.sysroot"
echo "$DIR: FreeBSD $VER $ARCH sysroot"
