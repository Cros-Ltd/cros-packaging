# cros-packaging

Packaging recipes that turn the `cros-shell`, `cros-helpers`, and
`cros-session` trees into distributable artifacts:

- `tarball/`: `make-tarball.sh glibc` produces
  `cros-<ver>-glibc-x86_64.tar.zst` with idempotent
  `install.sh`/`uninstall.sh` (any glibc distro).
- `void/`: xbps-src template; its `distfiles` points at the published
  GitHub release tarball (see the template header for the local-build
  override).
- `arch/`: AUR-ready `cros-bin` PKGBUILD (not yet published; see
  `arch/README.md` for the author's publish steps) plus a `cros-git`
  stub.
- `debian/`: `cros-bin` `.deb` for Debian 13 and Ubuntu 24.04+
  (`build-deb.sh` + `dpkg-deb`).
- `fedora/`: `cros-bin` RPM spec (Copr path documented, not
  uploaded).
- `systemd/`: canonical copies of the helpers' systemd units;
  each distro dir carries its own copies of the same files.
- `build-all.sh`: builds `.pkg.tar.zst`, `.deb`, `.rpm`, and
  `.xbps` from the release tarball into `dist/` with `SHA256SUMS`
  (host tools or the project distroboxes; no CI).

**Status: alpha.** Releases are snapshots of the frozen pin
`160.0.8177.0`; see the
[roadmap](https://github.com/Cros-Ltd/cros-docs/blob/main/ROADMAP.md) and
[release notes](https://github.com/Cros-Ltd/cros-docs/blob/main/releases/v0.1.0-alpha.md).

- Install: [cros-docs install guides](https://github.com/Cros-Ltd/cros-docs/blob/main/install/minimal-system.md)
- Contribute: [CONTRIBUTING.md](CONTRIBUTING.md)

Packaging of code based in part on AuraDE (https://github.com/Cam396/aurade)
and neo-lacros by Shadichy (BSD-3-Clause); see `NOTICE`.
