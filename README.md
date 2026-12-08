# budyk-static-deps

The static libraries [budyk](https://github.com/click0/budyk) links into
its single static binary, built from pinned sources:

| Library | Version | Archive | Licence |
|---|---|---|---|
| [libyaml](https://pyyaml.org/wiki/LibYAML) | 0.2.7 | `lib/libyaml.a` | MIT |
| [Lua](https://www.lua.org/) | 5.4.8 | `lib/liblua-5.4.a` | MIT |
| [Argon2](https://github.com/P-H-C/phc-winner-argon2) | 20190702 | `lib/libargon2.a` | CC0 / Apache-2.0 |

Why: FreeBSD's libyaml package has had no static archive since 0.2.7 (the
port is configured `--disable-static`), so a static build of budyk on
FreeBSD found none. Lua and Argon2 are here too, so that the static
binary takes all three from one place, at versions chosen here rather
than whatever the packages are at that week.

## Targets

| Target | Built for | Tested on |
|---|---|---|
| `freebsd14-amd64` | FreeBSD 14.4 (works on later 14.x) | FreeBSD 14.4 amd64 |
| `freebsd14-aarch64` | FreeBSD 14.4 | FreeBSD 14.4 arm64 (emulated) |
| `freebsd15-amd64` | FreeBSD 15.1 | FreeBSD 15.1 amd64 |
| `freebsd15-aarch64` | FreeBSD 15.1 | FreeBSD 15.1 arm64 (emulated) |
| `linux-amd64` | glibc, Ubuntu 24.04 | Ubuntu 24.04 |

The FreeBSD targets are cross-compiled on Linux with clang against the
release's `base.txz`, as budyk's own cross build is. Every object gets
budyk's hardening flags (`-fstack-protector-strong -D_FORTIFY_SOURCE=2
-fstack-clash-protection`, `-fcf-protection=full` on amd64, `-fPIC`).
Each library is otherwise built as its own Makefile builds it: Lua as
its `bsd` or `linux` target, with `LUA_COMPAT_5_3`; Argon2's reference
code (`src/ref.c`), which is also what FreeBSD's port builds. The exact
compiler and flags are in each archive's
`share/budyk-static-deps/BUILDINFO`.

## Using an archive

Each release has, per target, `budyk-static-deps-VERSION-TARGET.tar.gz`,
its `.sha256`, and `SHA256SUMS` over all of them. An archive holds one
directory laid out as FreeBSD's packages are under `/usr/local`:

```
include/yaml.h  include/argon2.h  include/lua54/{lua.h,luaconf.h,lualib.h,lauxlib.h,lua.hpp}
lib/libyaml.a   lib/libargon2.a   lib/liblua-5.4.a
share/licenses/{libyaml,lua,argon2}/   share/budyk-static-deps/BUILDINFO
```

```sh
sha256sum -c budyk-static-deps-1.0.0-freebsd14-amd64.tar.gz.sha256
mkdir -p /opt/budyk-deps
tar -xzf budyk-static-deps-1.0.0-freebsd14-amd64.tar.gz --strip-components=1 -C /opt/budyk-deps
cmake -B build -DCMAKE_PREFIX_PATH=/opt/budyk-deps     # in budyk's tree
```

For budyk's cross build, unpack it into the sysroot's `usr/local`
instead: CMake then finds the three archives where the packages' were.

## Building

```sh
scripts/fetch-sources.sh src                       # against deps.txt's SHA-256
scripts/build.sh linux-amd64 src out/linux-amd64
tests/build-test.sh linux-amd64 out/linux-amd64 deps_test

scripts/freebsd-sysroot.sh 14.4 amd64 sysroot-14.4-amd64   # needs clang, lld, llvm
FREEBSD_SYSROOT=$PWD/sysroot-14.4-amd64 scripts/build.sh freebsd14-amd64 src out/freebsd14-amd64
FREEBSD_SYSROOT=$PWD/sysroot-14.4-amd64 tests/build-test.sh freebsd14-amd64 out/freebsd14-amd64 deps_test

scripts/package.sh out/linux-amd64 budyk-static-deps-1.0.0-linux-amd64 dist
```

The archives are reproducible: the same sources, compiler and
`SOURCE_DATE_EPOCH` (the release commit's time, in CI) give the same
bytes, so a release can be checked by building it again.

## Licence

The scripts are BSD-3-Clause (`LICENSE`). Each library keeps its own
licence, shipped in the archive under `share/licenses/`.
