#!/bin/sh
# SPDX-License-Identifier: BSD-3-Clause
#
# Download the sources deps.txt pins into DIR, as NAME-VERSION.tar.gz:
#
#   scripts/fetch-sources.sh DIR
#
# Each is taken from the first of its URLs whose download has the pinned
# SHA-256; a file already in DIR with that hash is kept. Nothing else is
# trusted: a URL that answers with other bytes is skipped, and if none has
# the right ones the script fails.
#
# Needs curl and sha256sum.

set -eu
DIR=${1:?usage: fetch-sources.sh DIR}
HERE=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$DIR"

sha() { sha256sum "$1" | cut -c1-64; }

grep -vE '^[[:space:]]*(#|$)' "$HERE/deps.txt" | while read -r name ver want urls; do
    out="$DIR/$name-$ver.tar.gz"
    if [ -f "$out" ] && [ "$(sha "$out")" = "$want" ]; then
        echo "$name $ver: already in $DIR"
        continue
    fi
    got=
    for url in $urls; do
        if ! curl -fsSL --retry 3 -o "$out.part" "$url"; then
            echo "$name $ver: $url: download failed" >&2
            continue
        fi
        have=$(sha "$out.part")
        if [ "$have" = "$want" ]; then
            mv "$out.part" "$out"
            got=$url
            break
        fi
        echo "$name $ver: $url has sha256 $have, deps.txt says $want: skipped" >&2
    done
    rm -f "$out.part"
    if [ -z "$got" ]; then
        echo "fetch-sources.sh: no URL of $name $ver has sha256 $want" >&2
        exit 1
    fi
    echo "$name $ver: $got"
done
