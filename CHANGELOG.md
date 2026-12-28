# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/)
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

<!-- markdownlint-disable MD024 -->

## [Unreleased]

https://github.com/beplus/be/compare/v0.13.0...dev

## [v0.13.0] (12/18/2026)

`be auto` reads the pin from `beplus.json` (beplus Ecosystem P0-D4, where `beplus.json` takes in
`beplus.estate.json`). In each directory, from the current one up, a `beplus.json` that holds the
estate (a `cli` or an `infra` key at its root) decides; else `beplus.estate.json` there does, as
before. A `beplus.json` that only says what the repository is (its charter, its project, what
`beplus start` runs) is passed over, and one that is not JSON is reported rather than skipped.

An install fails when the beplus CLI it just installed cannot run. `be` used to lose the exit status
of `beplus --version`: a CLI that died at once was logged as `installed :` with nothing after it and
`be` exited 0, so a Docker build cached the broken layer and failed at a later step. That happened
with CLI 2.54.0 on `node:22.14-slim`, which lacks the `libatomic.so.1` its Node.js needs. Now `be`
runs the installed CLI first, and when it fails or prints no version, `be` exits 1 with an error that
holds the CLI's exit status and its own message. When the message names `libatomic.so.1`, the error
also says which package has it: `libatomic1` on Debian and Ubuntu, `libatomic` on Amazon Linux and
Fedora. This covers every way to install: `be auto`, `be install <version>`, `be <version>`,
`be latest` and the menu, whether the version was just downloaded or already cached. `be --download`
only fills the cache, and still does not run what it downloaded.

## [v0.12.0] (11/08/2026)

`be` tries a download again when it fails in a way that may pass, as `actions/setup-node` does
for Node: GitHub, which hosts the beplus CLI releases, answers 504 now and then, most often to
Actions runners, and one 504 used to fail the whole install. Every request `be` makes is covered:
the preflight of the tarball, its `SHA256SUMS`, the tarball itself and the release index. An HTTP
408, 429, 500, 502, 503 or 504, a host that does not resolve or answer, a dropped connection or a
timeout is tried again, up to 5 attempts in all, waiting 5, 10, 20 and then 40 seconds; anything
else, such as a 404, fails at once, as before. `BE_DOWNLOAD_ATTEMPTS` sets the number of attempts
(1 turns retrying off) and `BE_DOWNLOAD_RETRY_DELAY` the first wait in seconds, which doubles for
each later one; `be doctor` shows both. Each retry is logged on stderr, `--quiet` or not, as
`retrying : <url> answered HTTP 504; attempt 2 of 5 in 5 seconds`, and a last failure as
`gave up`. A failed attempt leaves nothing behind: a release index or `SHA256SUMS` is output only
once it has arrived whole. With wget, `be` makes one try at a time (`--tries=1`) and does the
retrying itself, so a 503 is retried too and a 504 is not retried twenty times over.

## [v0.11.0] (10/08/2026)

`@beplus/be` now releases the way every `@beplus/*` library does: one version per commit, built
once, promoted. A merge into `dev` that bumps the version tags it with a GitHub pre-release and
publishes the tarball to GitHub Packages and then to dev's CodeArtifact, `npm.beplus.cloud`, where
the estates' builds install `be` from. That registry had served 0.7.0 as `latest` since July,
because nothing published `be` there; a release that installed `be` after `beplus npm auth` got
0.7.0's `be auto`, which picks a Node version, and failed. Fast-forwarding `stage` publishes the
same bytes to stage's CodeArtifact. Fast-forwarding `prod` publishes them to prod's CodeArtifact
and turns the GitHub Release into a full release. Fast-forwarding `main`, the public channel,
publishes them to the public npm registry. `dev` is the default branch, and `scripts/install.sh`
installs from `main`. `bin/be` itself is unchanged. See docs/releasing.md.

## [v0.10.0] (10/07/2026)

Make `be auto` install exactly the beplus CLI version the repository pins, so that a CLI release
cannot change what a deploy runs without a commit in that repository. `auto` reads
`"cli": { "version": "x.y.z" }` from the nearest `beplus.estate.json`, in the current directory or
the closest one above it, and installs that version without consulting the release index. No
manifest, a manifest without a pin, a pin that is not one exact version (`2`, `2.11`, `latest`,
`^2.11.0`) or a file that is not valid JSON fails with a message naming the file; nothing falls
back to the newest release, and a manifest further up never stands in for the nearest one. A
leading `v` and pre-releases are accepted, as everywhere in `be`. The manifest is read with `node`,
or with `jq` where there is no `node`. `be ls-remote auto`, `be which auto`, `be run auto` and
`be exec auto` resolve the same pin.

`auto` no longer reads `.n-node-version`, `.node-version`, `.nvmrc` or `engines.node` in
`package.json`, which it inherited from `n` and which name Node.js versions, not beplus CLI ones.
The help text promised `.bepluscloud`, `.beplus-version` and `package.json`; none of them was ever
read, and `beplus.estate.json` is now the only place a repository pins its CLI.

## [v0.9.0] (10/02/2026)

Verify every download against the `SHA256SUMS` the beplus CLI release publishes beside its
tarballs, and extract only a match. A missing `SHA256SUMS`, a tarball it does not list or a
mismatch aborts with the URL and extracts nothing; until now a download's integrity rested on TLS
alone. Verifying uses `sha256sum`, or `shasum` where there is none. Both line forms the releases
use are read: `<hash>  <name>` from 2.x on, and v1.0.5's `<name>: <hash>`.

Detect the installed version by comparing `$BE_PREFIX/bin/beplus` with the downloads it was copied
from. With a 2.x CLI detection always came up empty, so `be prune` deleted the installed version
along with the rest.

Stop `be uninstall` at end of input, deleting nothing, as if answered no. It used to ask again for
ever.

Always download the `.tar.gz`. From major 4 on, `be` asked for a `.tar.xz`, which the beplus CLI
release does not publish; `--use-xz`, `--no-use-xz` and `BE_USE_XZ` are gone with it.

## [v0.8.0] (10/02/2026)

Resolve versions by SemVer precedence instead of trusting the order the release index arrives in.
The GitHub Releases API sorts by `created_at`, and every beplus/cli release shares one, so the list
tied and came back unordered — `be 2` could hand out a stage build published before the prod one,
and `be latest` could pick an older major. A release now always outranks the pre-releases it was
promoted from, and pre-release build numbers compare numerically (`beta.11` > `beta.2`).

## [v0.7.0] (07/03/2026)

Make `be latest`/`current`/`stable` install the newest official release, skipping pre-releases (explicit pre-release versions can still be installed)

## [v0.6.0] (07/03/2026)

Fix incomplete numeric versions so they filter by series again: `be ls-remote 1` lists only `1.x`, and `be 1`/`be install v1.2` resolve to the newest matching version

## [v0.5.0] (02/06/2026)

Fix the way env-specific versions are downloaded

## [v0.4.0] (02/06/2026)

Update the install script
Allow env-specific versions

## [v0.3.0] (06/09/2024)

Add the install script
Update the Makefile
Allow pre-release versions

## [v0.2.0] (09/23/2023)

Update the URL from which the actual available releases are being fetched.

## [v0.1.0] (12/20/2022)

Initial release of `@beplus/be`.

Interactively Manage Your `@beplus/cli` Versions.

This project is based on https://github.com/tj/n ❤️
