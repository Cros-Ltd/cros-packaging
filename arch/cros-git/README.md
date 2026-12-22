# cros-git (stub)

`PKGBUILD` here is a stub, on purpose. A from-source Cros build is a
full Chromium build — many hours and tens of gigabytes — and it is
not wired into a one-command Arch recipe today.

- For a ready binary, install `cros-bin` (see `../README.md`).
- To build from source, follow the build process in cros-docs
  (`build-process.md`): the `cros-shell` pin and patch series, then
  `tarball/make-tarball.sh` in cros-packaging — which is also how the
  tarball behind `cros-bin` is produced.

If a real `cros-git` recipe is ever written, it replaces this stub.
Until then, `makepkg` fails fast with these pointers instead of
pretending to build.
