# Fedora: cros-bin (.rpm)

`cros-bin.spec` repackages the published release tarball
(`cros-160.0.8177.0-glibc-x86_64.tar.zst`, sha256
`536253a31205a62a6f77fb2b9a80a9336b5268f610d7438b3d6d44ae4ec1d347`)
as an RPM. Nothing is compiled; `%install` lays out the tarball
trees and adds the systemd units from `files/systemd/`
(installed disabled, like the Void runit services).

## Build

```sh
# in a Fedora box (or natively on Fedora):
sudo dnf install rpm-build zstd
mkdir -p ~/rpmbuild/SOURCES ~/rpmbuild/SRPMS
cp cros-160.0.8177.0-glibc-x86_64.tar.zst ~/rpmbuild/SOURCES/
cp fedora/files/systemd/system/*.service fedora/files/systemd/user/*.service \
   fedora/cros-bin.spec ~/rpmbuild/SOURCES/ 2>/dev/null || true
cp fedora/files/systemd/system/*.service fedora/files/systemd/user/*.service ~/rpmbuild/SOURCES/
rpmbuild -ba fedora/cros-bin.spec   # or the copy in SOURCES/
```

`build-all.sh` at the repo root runs this for you and collects the
RPM into `dist/`.

## Install

```sh
sudo dnf install ./dist/cros-bin-160.0.8177.0-1.fcXX.x86_64.rpm
/usr/lib/cros-shell/chrome --version   # Chromium 160.0.8177.0
```

Fedora package names differ from the other distros (`dbus-daemon`,
`mesa-libgbm`, `xorg-x11-server-Xwayland`, `xrdb`); the spec's
`Requires:` carries the right ones, `alsa-lib` included (without
it the shell binary dies on load).

The session entry is `/usr/share/wayland-sessions/cros.desktop`;
pick **Cros** in the display manager or run `cros-session` from a
TTY. Remove with `sudo dnf remove cros-bin`.

Supervised helpers are optional (helpers run as session children
by default):

```sh
sudo systemctl enable cros-host-bridge cros-powerd cros-session-manager \
  cros-shill-nm-adapter cros-shim-spaced cros-shim-timedate
systemctl --user enable cros-desktop-bridge xdg-desktop-portal-cros
```

## Copr path (not done here)

Publishing to Copr needs the author's Copr account, so it is not
performed by this lot. When the author is ready:

1. Create the Copr project (e.g. `cros/cros`), enable the Fedora
   releases to build for.
2. Scratch-build first to proof the spec:
   `copr-cli buildpkg --name cros-bin fedora/cros-bin.spec`
   This uploads the spec plus the local `Source0`/`Source1..`
   files (tarball and the eight unit files next to the spec's
   `files/systemd/` copies staged into `SOURCES/`).
3. After the scratch build passes, register the spec in the
   project (from-scm or manual webhook) and trigger a build.
4. Users then enable the repo and `sudo dnf install cros-bin`.

Until then, the `dist/` RPM above is the deliverable, and
`install/fedora.md` in cros-docs documents it package-first.
