# CLAUDE.md — project context for Claude Code

## What is this project?

The static libraries budyk (click0/budyk) links into its single static
binary — libyaml, Lua 5.4, Argon2 — built from pinned sources for
FreeBSD 14 / 15 (amd64, aarch64) and Linux amd64, published as release
archives that budyk's CI and release builds download by SHA-256. It
exists because FreeBSD's libyaml package dropped its static archive at
0.2.7. BSD-3-Clause (the scripts); each library keeps its own licence.

## Layout

```
deps.txt                  — NAME VERSION SHA256 URL...: the one place versions live
scripts/fetch-sources.sh  — the sources, each against deps.txt's SHA-256
scripts/freebsd-sysroot.sh — base.txz of a FreeBSD release, MANIFEST-checked
scripts/target.sh         — what each TARGET is built with (sourced)
scripts/build.sh          — the three libraries for a TARGET into a prefix
scripts/package.sh        — a prefix into a reproducible tar.gz + .sha256
tests/deps_test.c         — uses each library; tests/build-test.sh links it
.github/workflows/build.yml — build, test (FreeBSD in a VM), publish
```

## Conventions

- A source's SHA-256 is the FreeBSD port's own (its `distinfo`:
  textproc/libyaml, lang/lua54, security/libargon2), checked against
  the download. Never a hash computed only from what was downloaded.
- Each library is built as its own Makefile builds it (source list read
  from that Makefile), plus budyk's hardening flags: no flags invented
  here. `BUILDINFO` in the archive says exactly what was used.
- Output is reproducible: `-ffile-prefix-map`, `ar D`, a sorted tar with
  fixed owners and `SOURCE_DATE_EPOCH`, `gzip -n`. A change that breaks
  that is a bug.
- POSIX sh, `shellcheck -x -s sh` clean (CI's lint job).
- Squash-merge; after the merge, confirm the tree on `main` is identical
  to the commit that was tested.

## Updating a library

1. In `deps.txt`, the new version and the SHA-256 from the FreeBSD
   port's `distinfo` once the port has it (or, before, from upstream's
   own published checksum, said so in the PR).
2. `VERSION` and `CHANGELOG.md` (`[Unreleased]` becomes the new version),
   following the versioning rule at the top of CHANGELOG.md.
3. PR; CI builds every target and runs the test on Linux and FreeBSD.
4. In budyk, the new archive hashes (a PR there, after the release).

## Release

Once the release commit is merged and its tree confirmed, the session
publishes it: Run workflow on `main` with `tag`:

```sh
gh api -X POST repos/click0/budyk-static-deps/actions/workflows/build.yml/dispatches \
  -f ref=main -f 'inputs[tag]=vX.Y.Z'
```

The workflow checks `VERSION` and the CHANGELOG section, builds and tests
every target, and creates the tag and the release (11 files: 5 archives,
their `.sha256`, `SHA256SUMS`). Verify it: tag → commit, the files,
`sha256sum -c`, and that a rebuild of one target gives the same bytes.
