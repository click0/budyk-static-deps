# Changelog

All notable changes to budyk-static-deps will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html):
a new major for a library's new major or minor version or a changed
archive layout, a new minor for a library's patch release or new build
flags, a new patch for a rebuild of the same.

## [Unreleased]

## [1.0.1] — 2026-12-09

The FreeBSD 14 archives are built against 14.5, the oldest supported
14.x from 2027: FreeBSD 14.4 reaches its end of life on 31 December
2026, after which its `base.txz` leaves download.freebsd.org. The same
sources and flags as 1.0.0; the test runs on FreeBSD 14.5 (amd64 and
arm64) instead of 14.4. Every archive is new bytes (the release
commit's time is in it), the layout and the names are not.

### Changed

- `freebsd14-amd64` and `freebsd14-aarch64`: built against FreeBSD 14.5's
  `base.txz`, tested on 14.5. A static program linked with them is for
  14.5 and later 14.x.

## [1.0.0] — 2026-12-08

The static libraries budyk links, built from their pinned sources for
FreeBSD 14 and 15 on amd64 and aarch64, and for Linux amd64: libyaml
0.2.7, Lua 5.4.8 and Argon2 20190702. FreeBSD's libyaml package has had
no static archive since 0.2.7 (its port is configured
`--disable-static`), which left every static FreeBSD build of budyk
without one; Lua and Argon2 are here too, so that budyk's static
binary takes all three from one place, at versions chosen here.

### Added

- `scripts/build.sh`: each library from its own source list and flags,
  as its Makefile would (Lua's `linux` or `bsd` target, Argon2's
  reference code as FreeBSD's port builds it), with budyk's hardening
  flags, into the layout of FreeBSD's packages under `/usr/local`
  (`include/lua54/`, `lib/liblua-5.4.a`, ...). Objects, archives and
  tarballs are reproducible: no build paths, no timestamps.
- `scripts/fetch-sources.sh`: the sources of `deps.txt`, each checked
  against the SHA-256 of the FreeBSD port's distinfo.
- `scripts/freebsd-sysroot.sh`: a FreeBSD release's headers and libraries
  from its `base.txz`, checked against the release's MANIFEST.
- `tests/deps_test.c`: a static program that uses each library (libyaml
  parses, Lua runs a chunk, Argon2's known answers), run in CI on Linux
  and on FreeBSD 14.4 and 15.1, amd64 and arm64.

[1.0.1]: https://github.com/click0/budyk-static-deps/releases/tag/v1.0.1
[1.0.0]: https://github.com/click0/budyk-static-deps/releases/tag/v1.0.0
