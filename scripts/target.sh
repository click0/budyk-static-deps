# SPDX-License-Identifier: BSD-3-Clause
# shellcheck shell=sh
# The variables target_setup sets are for the scripts that source this.
# shellcheck disable=SC2034
#
# Sourced by build.sh and tests/build-test.sh: what a TARGET is built with.
#
#   . scripts/target.sh; target_setup TARGET
#
# TARGET is linux-amd64 or freebsdN-amd64 / freebsdN-aarch64 (N a FreeBSD
# major version). A FreeBSD target needs FREEBSD_SYSROOT, a sysroot of a
# release of that major (scripts/freebsd-sysroot.sh); the compiler's
# target triple carries the release's version, read from its sys/param.h
# as budyk's toolchain file does.
#
# Sets OS, ARCH, CC, TFLAGS (the target's flags: --target, --sysroot),
# AR, HARDEN (the hardening flags of every object), STATIC_LDFLAGS and
# SYSLIBS (what a static program also links). CC, AR and EXTRA_CFLAGS
# may be set beforehand.

die() { echo "$0: $*" >&2; exit 1; }

target_setup() {
    case "$1" in
        linux-amd64)
            OS=linux ARCH=amd64
            CC=${CC:-gcc} AR=${AR:-ar} TFLAGS=
            STATIC_LDFLAGS=-static
            SYSLIBS="-lm -lpthread -ldl"
            ;;
        freebsd[0-9]*-amd64 | freebsd[0-9]*-aarch64)
            OS=freebsd ARCH=${1##*-}
            _major=${1#freebsd}
            _major=${_major%%-*}
            [ -n "${FREEBSD_SYSROOT:-}" ] || die "$1 needs FREEBSD_SYSROOT (scripts/freebsd-sysroot.sh)"
            _param=$FREEBSD_SYSROOT/usr/include/sys/param.h
            [ -f "$_param" ] || die "FREEBSD_SYSROOT=$FREEBSD_SYSROOT has no usr/include/sys/param.h"
            _fv=$(awk '$1 == "#define" && $2 == "__FreeBSD_version" { print $3; exit }' "$_param")
            [ "$((_fv / 100000))" = "$_major" ] ||
                die "$1 needs a FreeBSD $_major sysroot, FREEBSD_SYSROOT is __FreeBSD_version $_fv"
            case "$ARCH" in
                amd64) _ta=x86_64 ;;
                aarch64) _ta=aarch64 ;;
            esac
            CC=${CC:-clang} AR=${AR:-llvm-ar}
            TFLAGS="--target=$_ta-unknown-freebsd$((_fv / 100000)).$((_fv / 1000 % 100)) --sysroot=$FREEBSD_SYSROOT"
            STATIC_LDFLAGS="-static -fuse-ld=lld"
            SYSLIBS="-lm -lpthread"
            ;;
        *) die "TARGET is linux-amd64, freebsdN-amd64 or freebsdN-aarch64, not '$1'" ;;
    esac
    # As budyk's own objects are built (its CMakeLists.txt), so that a
    # static budyk is hardened throughout.
    HARDEN="-fPIC -fstack-protector-strong -D_FORTIFY_SOURCE=2 -fstack-clash-protection"
    [ "$ARCH" = amd64 ] && HARDEN="$HARDEN -fcf-protection=full"
    EXTRA_CFLAGS=${EXTRA_CFLAGS:-}
}

# The version deps.txt pins for NAME.
dep_version() {
    awk -v n="$1" '$1 == n { print $2; exit }' "$HERE/deps.txt"
}
