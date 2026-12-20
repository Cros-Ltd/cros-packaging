# Void Linux (xbps): Bluebird pilot

`srcpkgs/cros/` is a local xbps-src template (not sent upstream). It repackages
the release glibc tarball as a `cros` package with runit services.

## Build (inside the `cros-void` container)

The default path fetches the published tarball. The template's `distfiles`
points to the `v0.1.0-alpha` GitHub Release of cros-packaging, with a pinned
`checksum`. With network access, `./xbps-src pkg cros` is enough:

```sh
# once: checkout + bootstrap (in your own void-packages tree)
git clone --depth 1 https://github.com/void-linux/void-packages \
  /path/to/void-packages
cd /path/to/void-packages
./xbps-src binary-bootstrap

# every build: fresh template + package
rm -rf srcpkgs/cros
cp -a /path/to/cros-packaging/void/srcpkgs/cros srcpkgs/cros
./xbps-src pkg cros
```

Local build override (rebuilt tarball, not published): generate the tarball
with `tarball/make-tarball.sh glibc`, update the template's `checksum` to the
new `sha256sum`, and place the file in advance. The xbps-src fetch cannot see
your home directory, and the hook accepts the file only if the sha256 matches:

```sh
mkdir -p hostdir/sources/cros-160.0.8177.0
cp -a /path/to/cros-160.0.8177.0-glibc-x86_64.tar.zst \
  hostdir/sources/cros-160.0.8177.0/
./xbps-src pkg cros
```

Notes:

- `files/` mirrors the six runit system services in `cros-helpers/runit/`
  (only those with a `log/`). If they change, copy them again and check with
  `diff -r`.
- Library dependencies (NEEDED by `chrome`, including `alsa-lib`) are detected
  by xbps-src on its own. The template's `depends` lists only what the ELF scan
  cannot see (daemons, portal, python, GL, fonts), plus an explicit `alsa-lib`,
  to be safe.
- Services are installed disabled under `/etc/sv/`. Enabling one is a manual
  `ln -s` into the target (see `cros-docs/install/void.md`).

Installation and rollback on Bluebird: `cros-docs/install/void.md`.
