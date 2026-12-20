# cros-packaging

Packaging recipes that turn the `cros-shell`, `cros-helpers`, and
`cros-session` trees into distributable artifacts:

- `tarball/` — `make-tarball.sh glibc` produces
  `cros-<ver>-glibc-x86_64.tar.zst` with idempotent
  `install.sh`/`uninstall.sh` (any glibc distro).
- `void/` — xbps-src template; its `distfiles` points at the published
  GitHub release tarball (see the template header for the local-build
  override).

**Status: alpha.** Releases are snapshots of the frozen pin
`160.0.8177.0`; see the
[roadmap](https://github.com/Cros-Ltd/cros-docs/blob/main/ROADMAP.md) and
[release notes](https://github.com/Cros-Ltd/cros-docs/blob/main/releases/v0.1.0-alpha.md).

- Install: [cros-docs install guides](https://github.com/Cros-Ltd/cros-docs/blob/main/install/sistema-minimo.md)
- Contribute: [CONTRIBUTING.md](CONTRIBUTING.md)

Packaging of code based in part on AuraDE (https://github.com/Cam396/aurade)
and neo-lacros by Shadichy (BSD-3-Clause); see `NOTICE`.
