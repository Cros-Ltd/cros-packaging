# Debian and Ubuntu: cros-bin (.deb)

`build-deb.sh` repackages the published release tarball
(`cros-160.0.8177.0-glibc-x86_64.tar.zst`, sha256
`536253a31205a62a6f77fb2b9a80a9336b5268f610d7438b3d6d44ae4ec1d347`)
as one `.deb` for Debian 13 and Ubuntu 24.04 or newer
(`cros-bin_160.0.8177.0-1_amd64.deb`). Nothing is compiled; the
script stages the tarball trees, adds the systemd units from
`files/systemd/` (installed disabled, like the Void runit
services), and packs with `dpkg-deb --root-owner-group`.

## Build

```sh
# once: download the tarball (URL in the PKGBUILD / spec / template)
curl -LO https://github.com/Cros-Ltd/cros-packaging/releases/download/v0.1.0-alpha/cros-160.0.8177.0-glibc-x86_64.tar.zst
sha256sum cros-160.0.8177.0-glibc-x86_64.tar.zst   # must match above

# in a Debian/Ubuntu box with dpkg-deb (or natively on either distro):
sudo apt install dpkg-dev zstd        # dpkg-deb comes with dpkg
./debian/build-deb.sh /path/to/cros-160.0.8177.0-glibc-x86_64.tar.zst ./dist
```

`build-all.sh` at the repo root runs this script for you.

## Install

```sh
sudo apt install ./dist/cros-bin_160.0.8177.0-1_amd64.deb
/usr/lib/cros-shell/chrome --version   # Chromium 160.0.8177.0
```

Dependencies use alternatives where Debian and Ubuntu renamed a
package (`libgtk-3-0t64 | libgtk-3-0`, `libasound2t64 |
libasound2`). `libasound2t64` is required — without it the shell
binary dies on load.

`xwayland-satellite` is a **Recommends**, not a Depends:
**it is not packaged on Debian 13** (checked 2026-12-20), so apt
skips the missing recommendation with a warning and installs the
rest. Native Wayland apps work without it; older X11 apps have no
bridge until the package exists. On Ubuntu the recommendation
resolves the same way when the package is available there.

The session entry is `/usr/share/wayland-sessions/cros.desktop`;
pick **Cros** in the display manager or run `cros-session` from a
TTY. Remove with `sudo apt remove cros-bin` (system dependencies
stay; other desktops use them too).

## Repository path (not done here)

To serve the `.deb` from a small apt repository later, add the
built file with `dpkg-scanpackages` and publish the directory with
any static file server, then users add it as a `deb [trusted=yes]`
source. No repository is published by this lot; the `.deb` file
above is the deliverable.
