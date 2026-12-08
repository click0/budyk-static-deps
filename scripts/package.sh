#!/bin/sh
# SPDX-License-Identifier: BSD-3-Clause
#
# Pack a PREFIX that build.sh made into DISTDIR/NAME.tar.gz, with a
# NAME.tar.gz.sha256 beside it in GNU format (`sha256sum -c` reads it):
#
#   scripts/package.sh PREFIX NAME DISTDIR
#
# The archive holds one directory, NAME, and is the same bytes for the
# same files: entries in name order, owner and group 0, every time
# SOURCE_DATE_EPOCH (the commit's, in CI; 0 when unset), gzip without a
# name or time. Unpack it into /usr/local, or anywhere, with
# `tar -xzf NAME.tar.gz --strip-components=1 -C DIR`.
#
# Needs GNU tar, gzip and sha256sum.

set -eu
PREFIX=${1:?usage: package.sh PREFIX NAME DISTDIR}
NAME=${2:?usage: package.sh PREFIX NAME DISTDIR}
DIST=${3:?usage: package.sh PREFIX NAME DISTDIR}
export LC_ALL=C

mkdir -p "$DIST"
DIST=$(cd "$DIST" && pwd)
W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
cp -R "$PREFIX" "$W/$NAME"
tar --sort=name --owner=0 --group=0 --numeric-owner \
    --mtime="@${SOURCE_DATE_EPOCH:-0}" --format=gnu \
    -C "$W" -cf - "$NAME" | gzip -9n > "$DIST/$NAME.tar.gz"
(cd "$DIST" && sha256sum "$NAME.tar.gz" > "$NAME.tar.gz.sha256")
cat "$DIST/$NAME.tar.gz.sha256"
